import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/ocr/ocr_runner.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_header.dart';
import '../../catalog/domain/catalog_models.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../domain/prescription_models.dart';
import 'easy_auth/easy_auth_flow.dart';

class PrescriptionPhotoPage extends ConsumerStatefulWidget {
  const PrescriptionPhotoPage({super.key, required this.fromOnboarding});

  final bool fromOnboarding;

  @override
  ConsumerState<PrescriptionPhotoPage> createState() =>
      _PrescriptionPhotoPageState();
}

enum _OptionalDrugField {
  oneDose('1회 투약량', 20, example: '예: 0.5'),
  dailyDoses('1일 투여횟수', 20, example: '예: 3회'),
  totalDosingDays('총 투약일수', 20, example: '예: 3일');

  const _OptionalDrugField(this.label, this.maxLength, {required this.example});

  final String label;
  final int maxLength;
  final String example;

  bool get isCount => this == dailyDoses || this == totalDosingDays;

  int? parseCount(String input) {
    final suffix = this == dailyDoses ? '회' : '일(?:분)?';
    final pattern = RegExp(r'^(\d+)\s*' + '(?:$suffix)?' + r'$');
    final value = int.tryParse(pattern.firstMatch(input)?.group(1) ?? '');
    return value != null && value > 0 ? value : null;
  }
}

class _PrescriptionPhotoPageState extends ConsumerState<PrescriptionPhotoPage> {
  final _text = TextEditingController();
  static const _maxQueryLength = 50;

  final _drugs = <PrescribedDrug>[];
  PrescribedDrug? _selectedDrug;
  int? _optionalDrugIndex;
  final _detailValues = <_OptionalDrugField, String>{};
  _OptionalDrugField _detailField = _OptionalDrugField.oneDose;
  bool _showSteps = false;
  bool _manualQuery = false;
  Timer? _searchDebounce;
  String _query = '';
  ui.Image? _photo;
  List<_RecognizedWord> _words = const [];
  final _selectedWords = <_RecognizedWord>{};
  String? _ocrMessage;
  bool _busy = false;
  bool _selectingDate = false;
  String _dateText = '';
  DateTime? _recognizedDate;
  bool _editingDate = false;
  String? _error;
  final _pointers = <int, Offset>{};
  bool _pinching = false;
  double _zoom = 1;
  Offset _photoOffset = Offset.zero;

  PrescribedDrug? get _pendingDrug {
    final index = _optionalDrugIndex;
    return index == null ? null : _drugs[index];
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _text.dispose();
    _photo?.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    File? pickedFile;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        requestFullMetadata: false,
      );
      if (picked == null) return;
      pickedFile = File(picked.path);
      if (!mounted) return;
      final codec = await ui.instantiateImageCodec(await picked.readAsBytes());
      final ui.Image photo;
      try {
        photo = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
      if (!mounted) {
        photo.dispose();
        return;
      }
      final previous = _photo;
      setState(() {
        _photo = photo;
        _zoom = 1;
        _photoOffset = Offset.zero;
        _pointers.clear();
        _words = const [];
        _ocrMessage = null;
        _drugs.clear();
        _optionalDrugIndex = null;
        _detailValues.clear();
        _showSteps = true;
        _resetSelection();
        _dateText = '';
        _recognizedDate = null;
        _selectingDate = false;
      });
      previous?.dispose();
      await _recognizePhoto(photo);
      if (mounted) _showDate();
    } on Exception {
      if (mounted) setState(() => _error = '사진을 열지 못했어요. 다른 사진으로 시도해 주세요.');
    } finally {
      try {
        await pickedFile?.delete();
      } on FileSystemException {
        // The picker cache may have already been cleared.
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recognizePhoto(ui.Image photo) async {
    Directory? temporary;
    try {
      // Use the same pixels for OCR and the preview so EXIF rotation
      // cannot put the boxes on a different part of the photo.
      final png = await photo.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw const FormatException('Could not encode photo');
      if (!mounted) return;
      temporary = await Directory.systemTemp.createTemp('prescription_ocr_');
      final file = await File('${temporary.path}/photo.png').writeAsBytes(
        png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      );
      if (!mounted) return;
      final result = await runOcr(
        file.path,
        language: 'kor+eng',
        engine: OcrEngineChoice.mlKit,
      ).timeout(const Duration(seconds: 45));
      if (!mounted) return;
      final words = _recognizedWords(result.layout, photo);
      setState(() {
        _words = words;
        _recognizedDate = _dateFromOcr(result.text);
        if (words.isEmpty) _ocrMessage = '사진에서 글자를 찾지 못했어요.';
      });
    } on Exception {
      if (mounted) {
        setState(() => _ocrMessage = '사진의 글자를 인식하지 못했어요.');
      }
    } finally {
      try {
        await temporary?.delete(recursive: true);
      } on FileSystemException {
        // The temporary directory may have already been cleared.
      }
    }
  }

  void _toggleWords(Iterable<_RecognizedWord> words) {
    if (_busy || _pinching) return;
    FocusScope.of(context).unfocus();
    _searchDebounce?.cancel();
    setState(() {
      if (words.every(_selectedWords.contains)) {
        _selectedWords.removeAll(words);
      } else {
        _selectedWords.addAll(words);
      }
      final value = _selectionText();
      _error = null;
      if (_pendingDrug != null) {
        _text.text = value;
      } else if (_selectingDate) {
        _text.text =
            _formatDate(_parseDate(value) ?? _dateFromOcr(value)) ?? value;
      } else {
        _selectedDrug = null;
        _manualQuery = false;
        _query = _searchQuery(value);
        _text.text = _query;
      }
    });
  }

  String _selectionText() {
    final lines = <int, List<_RecognizedWord>>{};
    for (final word in _words) {
      (lines[word.lineIndex] ??= []).add(word);
    }
    final selectedLines = <String>[];
    for (final line in lines.values) {
      final selected = line.where(_selectedWords.contains).toList();
      if (selected.isEmpty) continue;
      selectedLines.add(
        selected.length == line.length
            ? line.first.lineText
            : selected.map((word) => word.text).join(' '),
      );
    }
    return selectedLines.join(' ');
  }

  void _selectAt(Offset position, double imageWidth, {bool wholeLine = false}) {
    if (_busy || _pinching) return;
    const touchMargin = 10.0;
    _RecognizedWord? nearest;
    var bestDistance = touchMargin;
    var bestCenterDistance = double.infinity;
    for (final word in _words) {
      final box = _scaleBox(word.box, imageWidth);
      final closest = Offset(
        position.dx.clamp(box.left, box.right),
        position.dy.clamp(box.top, box.bottom),
      );
      final distance = (position - closest).distance;
      final centerDistance = (position - box.center).distanceSquared;
      if (distance < bestDistance ||
          (distance == bestDistance && centerDistance < bestCenterDistance)) {
        nearest = word;
        bestDistance = distance;
        bestCenterDistance = centerDistance;
      }
    }
    if (nearest == null) return;
    final word = nearest;
    _toggleWords(
      wholeLine
          ? _words.where((item) => item.lineIndex == word.lineIndex)
          : [word],
    );
  }

  String _searchQuery(String value) => value
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .characters
      .take(_maxQueryLength)
      .join();

  void _resetSelection() {
    _searchDebounce?.cancel();
    _selectedDrug = null;
    _manualQuery = false;
    _query = '';
    _selectedWords.clear();
    _error = null;
    _text.clear();
  }

  void _searchFromInput(String value, {bool submit = false}) {
    _searchDebounce?.cancel();
    final query = _searchQuery(value);
    if (submit && query.isNotEmpty && query == _query) {
      ref.invalidate(catalogSearchProvider(query));
    }
    setState(() {
      if (!submit) _selectedWords.clear();
      _manualQuery = true;
      _selectedDrug = null;
      _error = null;
      _query = submit ? query : '';
    });
    if (!submit && query.isNotEmpty) {
      _searchDebounce = Timer(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => _query = query);
      });
    }
  }

  String _nameKey(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll('밀리그램', 'mg')
      .replaceAll('밀리그람', 'mg');

  bool _isAdded(PrescribedDrug item) =>
      _drugs.any((drug) => _nameKey(drug.name) == _nameKey(item.name));

  ({List<PrescribedDrug> drugs, bool exact}) _matchedDrugs(
    List<CatalogSearchItem> items,
  ) {
    final query = _nameKey(_query);
    final exactItems = _manualQuery
        ? const <CatalogSearchItem>[]
        : items.where((item) {
            final name = _nameKey(item.name);
            if (name == query) return true;
            // The catalog can append the active ingredient in parentheses.
            return item.ingredients.any(
              (ingredient) => name == '$query(${_nameKey(ingredient)})',
            );
          }).toList();
    final names = <String, String>{};
    for (final item in exactItems.isEmpty ? items : exactItems) {
      names.putIfAbsent(_nameKey(item.name), () => item.name);
    }
    return (
      exact: exactItems.isNotEmpty && names.length == 1,
      drugs: [for (final name in names.values) PrescribedDrug(name: name)],
    );
  }

  void _openDrugSelection() {
    setState(() {
      _resetSelection();
      _showSteps = false;
    });
  }

  void _confirmDrug(PrescribedDrug drug) {
    if (_isAdded(drug)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _drugs.add(drug);
      _resetSelection();
    });
  }

  String? _detailValue(PrescribedDrug drug, _OptionalDrugField field) =>
      switch (field) {
        _OptionalDrugField.oneDose => drug.dosePerTime,
        _OptionalDrugField.dailyDoses => drug.timesPerDay?.toString(),
        _OptionalDrugField.totalDosingDays => drug.days?.toString(),
      };

  void _openDosingStep() {
    if (_drugs.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _showSteps = false;
      _loadOptionalDrug(0);
    });
  }

  void _loadOptionalDrug(int index) {
    _resetSelection();
    _optionalDrugIndex = index;
    _detailField = _OptionalDrugField.oneDose;
    _detailValues.clear();
    final drug = _drugs[index];
    for (final field in _OptionalDrugField.values) {
      if (_detailValue(drug, field) case final value?) {
        _detailValues[field] = value;
      }
    }
    _text.text = _detailValues[_detailField] ?? '';
  }

  void _captureDetailInput() {
    final value = _text.text.trim();
    if (value.isEmpty) {
      _detailValues.remove(_detailField);
    } else {
      _detailValues[_detailField] = value;
    }
  }

  void _switchOptionalField(_OptionalDrugField field) {
    if (_detailField == field) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _captureDetailInput();
      _detailField = field;
      _selectedWords.clear();
      _error = null;
      _text.text = _detailValues[field] ?? '';
    });
  }

  void _saveDrugDetails() {
    final index = _optionalDrugIndex!;
    final drug = _drugs[index];
    FocusScope.of(context).unfocus();
    setState(() {
      _captureDetailInput();
      for (final entry in _detailValues.entries) {
        final field = entry.key;
        final value = entry.value;
        final error = value.characters.length > field.maxLength
            ? '${field.label}은(는) ${field.maxLength}자까지 입력할 수 있어요.'
            : field.isCount && field.parseCount(value) == null
            ? '${field.label}은(는) 양의 정수로 입력해 주세요.'
            : null;
        if (error != null) {
          _detailField = field;
          _text.text = value;
          _selectedWords.clear();
          _error = error;
          return;
        }
      }
      final dailyDoses = _detailValues[_OptionalDrugField.dailyDoses];
      final totalDosingDays = _detailValues[_OptionalDrugField.totalDosingDays];
      _drugs[index] = PrescribedDrug(
        name: drug.name,
        itemSeq: drug.itemSeq,
        effect: drug.effect,
        dosePerTime: _detailValues[_OptionalDrugField.oneDose],
        timesPerDay: dailyDoses == null
            ? null
            : _OptionalDrugField.dailyDoses.parseCount(dailyDoses),
        days: totalDosingDays == null
            ? null
            : _OptionalDrugField.totalDosingDays.parseCount(totalDosingDays),
        ingredients: drug.ingredients,
        content: drug.content,
        formula: drug.formula,
        drugCode: drug.drugCode,
        atcCode: drug.atcCode,
      );
      if (index + 1 < _drugs.length) {
        _loadOptionalDrug(index + 1);
      } else {
        _returnToSteps();
      }
    });
  }

  void _showDate() {
    setState(() {
      _resetSelection();
      _showSteps = false;
      _selectingDate = true;
      _text.text = _dateText.isNotEmpty
          ? _dateText
          : _formatDate(_recognizedDate) ?? '';
      _editingDate = _text.text.isEmpty;
    });
  }

  void _confirmDate(DateTime date) {
    FocusScope.of(context).unfocus();
    setState(() {
      _dateText = _formatDate(date)!;
      _selectingDate = false;
      _resetSelection();
    });
  }

  void _returnToSteps() {
    _optionalDrugIndex = null;
    _detailValues.clear();
    _selectingDate = false;
    _showSteps = true;
    _resetSelection();
  }

  DateTime? _dateFromOcr(String text) {
    final dates = <DateTime>{};
    final pattern = RegExp(
      r'(?<![0-9])\d{4}[ \t]*-[ \t]*\d{2}[ \t]*-[ \t]*\d{2}(?![0-9])',
    );
    for (final match in pattern.allMatches(text)) {
      if (_parseDate(match[0]!) case final date?) dates.add(date);
    }
    return dates.length == 1 ? dates.single : null;
  }

  DateTime? _parseDate(String value) {
    final digits = RegExp(r'^\s*(\d{4})(\d{2})(\d{2})\s*$').firstMatch(value);
    final separated = RegExp(
      r'^\s*(\d{4})\s*[./년-]\s*(\d{1,2})\s*[./월-]\s*(\d{1,2})\s*[.일]?\s*$',
    ).firstMatch(value);
    final match = digits ?? separated;
    if (match == null) return null;
    final year = int.parse(match[1]!);
    final month = int.parse(match[2]!);
    final day = int.parse(match[3]!);
    final date = DateTime(year, month, day);
    return year > 0 &&
            date.year == year &&
            date.month == month &&
            date.day == day
        ? date
        : null;
  }

  String? _formatDate(DateTime? date) =>
      date?.toIso8601String().split('T').first;

  void _review(DateTime date) {
    final prescription = Prescription(
      id: 'photo-${DateTime.now().microsecondsSinceEpoch}',
      source: PrescriptionSource.photo,
      date: date,
      dispensed: true,
      drugs: List.of(_drugs),
    );
    ref
        .read(prescriptionImportDraftProvider.notifier)
        .reviewEntered(prescription, fromOnboarding: widget.fromOnboarding);
    context.pushNamed(Routes.importReview);
  }

  void _zoomPhoto({
    required double factor,
    required Offset from,
    required Offset to,
    required Rect base,
    required Rect viewport,
  }) {
    final zoom = (_zoom * factor).clamp(1.0, 5.0);
    final offset =
        to -
        base.topLeft -
        (from - base.topLeft - _photoOffset) * (zoom / _zoom);
    _zoom = zoom;
    double clampAxis(
      double offset,
      double imageStart,
      double imageLength,
      double viewportLength,
    ) {
      final centered = (viewportLength - imageLength * zoom) / 2 - imageStart;
      if (zoom == 1) return centered;
      final edge = viewportLength - imageLength * zoom;
      final margin = viewportLength * .12;
      return offset.clamp(
        math.min(edge, 0) - imageStart - margin,
        math.max(edge, 0) - imageStart + margin,
      );
    }

    _photoOffset = Offset(
      clampAxis(offset.dx, base.left, base.width, viewport.width),
      clampAxis(offset.dy, base.top, base.height, viewport.height),
    );
  }

  void _movePointer(int pointer, Offset position, Rect base, Rect viewport) {
    if (!_pointers.containsKey(pointer)) return;
    if (_pointers.length > 1) {
      final firstTwo = _pointers.keys.take(2).toList();
      final oldA = _pointers[firstTwo.first]!;
      final oldB = _pointers[firstTwo.last]!;
      _pointers[pointer] = position;
      final newA = _pointers[firstTwo.first]!;
      final newB = _pointers[firstTwo.last]!;
      final previousSpan = (oldA - oldB).distance;
      if (previousSpan == 0) return;
      setState(
        () => _zoomPhoto(
          factor: (newA - newB).distance / previousSpan,
          from: (oldA + oldB) / 2,
          to: (newA + newB) / 2,
          base: base,
          viewport: viewport,
        ),
      );
      return;
    }
    final previous = _pointers[pointer]!;
    _pointers[pointer] = position;
    if (_zoom <= 1) return;
    setState(
      () => _zoomPhoto(
        factor: 1,
        from: previous,
        to: position,
        base: base,
        viewport: viewport,
      ),
    );
  }

  Widget _photoPreview(ui.Image photo, {required bool showControls}) {
    const toolbarHeight = 48.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth,
          constraints.maxHeight - (showControls ? toolbarHeight : 0),
        );
        final photoSize = Size(photo.width.toDouble(), photo.height.toDouble());
        final fitted = applyBoxFit(BoxFit.contain, photoSize, size).destination;
        final width = fitted.width;
        final viewport = Offset.zero & (size / width);
        final base = Alignment.center.inscribe(fitted / width, viewport);
        final imageRect = (base.topLeft + _photoOffset) & (base.size * _zoom);
        final imageWidth = imageRect.width * width;

        void zoomAtCenter(double factor) => setState(
          () => _zoomPhoto(
            factor: factor,
            from: viewport.center,
            to: viewport.center,
            base: base,
            viewport: viewport,
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _PhotoFrame(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) {
                    if (_busy) return;
                    if (_pointers.isEmpty) _pinching = false;
                    _pointers[event.pointer] = event.localPosition / width;
                    if (_pointers.length > 1) _pinching = true;
                  },
                  onPointerMove: (event) => _movePointer(
                    event.pointer,
                    event.localPosition / width,
                    base,
                    viewport,
                  ),
                  onPointerUp: (event) => _pointers.remove(event.pointer),
                  onPointerCancel: (event) => _pointers.remove(event.pointer),
                  child: ColoredBox(
                    color: AppColors.bgPage,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        Positioned(
                          left: imageRect.left * width,
                          top: imageRect.top * width,
                          width: imageRect.width * width,
                          height: imageRect.height * width,
                          child: ClipRect(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              excludeFromSemantics: true,
                              onTapUp: (event) =>
                                  _selectAt(event.localPosition, imageWidth),
                              onLongPressStart: (event) => _selectAt(
                                event.localPosition,
                                imageWidth,
                                wholeLine: true,
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  RawImage(image: photo, fit: BoxFit.fill),
                                  for (final word in _words)
                                    Positioned.fromRect(
                                      rect: _scaleBox(word.box, imageWidth),
                                      child: Semantics(
                                        label: word.text,
                                        button: true,
                                        selected: _selectedWords.contains(word),
                                        onTap: () => _toggleWords([word]),
                                        onLongPress: () => _toggleWords(
                                          _words.where(
                                            (item) =>
                                                item.lineIndex ==
                                                word.lineIndex,
                                          ),
                                        ),
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            border: Border.all(
                                              color:
                                                  _selectedWords.contains(word)
                                                  ? const Color(0xFFC49000)
                                                  : AppColors.primary,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              3,
                                            ),
                                            color: _selectedWords.contains(word)
                                                ? const Color(0x66FFEB3B)
                                                : AppColors.primary.withAlpha(
                                                    32,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (showControls)
              SizedBox(
                height: toolbarHeight,
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: '사진 축소',
                      icon: const Icon(Icons.remove),
                      onPressed: _busy || _zoom <= 1
                          ? null
                          : () => zoomAtCenter(1 / 1.5),
                    ),
                    SizedBox(
                      width: 58,
                      child: Text(
                        '${(_zoom * 100).round()}%',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: '사진 확대',
                      icon: const Icon(Icons.add),
                      onPressed: _busy || _zoom >= 5
                          ? null
                          : () => zoomAtCenter(1.5),
                    ),
                    const Spacer(),
                    _replacePhotoMenu(),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _showAddedDrugs() async {
    final index = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('확정한 약 ${_drugs.length}개'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, drug) in _drugs.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(drug.name),
                trailing: IconButton(
                  tooltip: '확정 목록에서 빼기',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context, index),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
    if (mounted && index != null) setState(() => _drugs.removeAt(index));
  }

  Widget _drugResults(
    AsyncValue<List<CatalogSearchItem>>? search,
    List<PrescribedDrug> matches,
    PrescribedDrug? candidate, {
    required bool exact,
  }) {
    if (search == null) return const SizedBox.shrink();
    if (search.isLoading) {
      return const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(),
      );
    }
    if (search.hasError || matches.isEmpty) {
      return Text(
        _manualQuery
            ? '약품명을 찾지 못했어요. 이름을 바꿔 검색하거나 사진에서 다른 글자를 눌러 주세요.'
            : '약품명을 확인하지 못했어요. 사진에서 다른 글자를 눌러 주세요.',
      );
    }
    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: matches.length + (exact ? 0 : 1),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s8),
      itemBuilder: (context, index) {
        if (!exact && index == 0) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.s8),
            child: Text('약봉투에 적힌 약품명을 골라 주세요.'),
          );
        }
        final item = matches[exact ? index : index - 1];
        final added = _isAdded(item);
        final selected = !added && candidate?.name == item.name;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.lineDefault,
            ),
          ),
          selectedTileColor: AppColors.brandSurface,
          title: Text(
            item.name,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: added ? const Text('이미 확정한 약이에요.') : null,
          selected: selected,
          enabled: !added,
          trailing: added
              ? null
              : Icon(
                  selected ? Icons.check_circle_outline : Icons.circle_outlined,
                  color: selected ? AppColors.primary : AppColors.iconMuted,
                ),
          onTap: exact || added
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  setState(() => _selectedDrug = item);
                },
        );
      },
    );
  }

  Widget _inputField(DateTime? date) => TextField(
    controller: _text,
    onChanged: _selectingDate
        ? (_) => setState(() {
            _selectedWords.clear();
            _error = null;
          })
        : (value) => _searchFromInput(value),
    onSubmitted: _selectingDate
        ? null
        : (value) => _searchFromInput(value, submit: true),
    inputFormatters: _selectingDate
        ? null
        : [LengthLimitingTextInputFormatter(_maxQueryLength)],
    textInputAction: _selectingDate
        ? TextInputAction.done
        : TextInputAction.search,
    decoration: InputDecoration(
      labelText: _selectingDate ? '날짜 직접 입력' : '약품명 검색',
      hintText: _selectingDate ? 'YYYY-MM-DD' : null,
      errorText: _selectingDate && _text.text.trim().isNotEmpty && date == null
          ? 'YYYY-MM-DD 형식으로 입력해 주세요.'
          : null,
    ),
  );

  Widget _detailInput() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.s8,
    children: [
      DropdownButton<_OptionalDrugField>(
        value: _detailField,
        isExpanded: true,
        menuMaxHeight: 320,
        items: [
          for (final field in _OptionalDrugField.values)
            DropdownMenuItem(value: field, child: Text(field.label)),
        ],
        onChanged: _busy
            ? null
            : (field) {
                if (field != null) _switchOptionalField(field);
              },
      ),
      TextField(
        controller: _text,
        enabled: !_busy,
        minLines: 1,
        maxLines: 2,
        onChanged: (_) => setState(() {
          _selectedWords.clear();
          _error = null;
        }),
        decoration: InputDecoration(
          labelText: _detailField.label,
          hintText: _detailField.example,
        ),
      ),
    ],
  );

  Widget _stepProgress() {
    final dateConfirmed = _dateText.isNotEmpty;
    final drugConfirmed = _drugs.isNotEmpty;
    final dosingEntered = _drugs.any(
      (drug) => _OptionalDrugField.values.any(
        (field) => _detailValue(drug, field) != null,
      ),
    );
    final active = _selectingDate || !dateConfirmed
        ? 0
        : !drugConfirmed || (!_showSteps && _pendingDrug == null)
        ? 1
        : 2;
    final canNavigate = _showSteps && !_busy;

    return _PhotoStepProgress(
      active: active,
      progress: dateConfirmed ? (drugConfirmed ? 1 : .5) : 0,
      steps: [
        (
          label: '날짜 확인',
          status: dateConfirmed ? _dateText : '필수',
          done: dateConfirmed,
          onTap: canNavigate ? _showDate : null,
        ),
        (
          label: '약품명 선택',
          status: drugConfirmed ? '${_drugs.length}개 확정' : '필수',
          done: drugConfirmed,
          onTap: canNavigate && dateConfirmed ? _openDrugSelection : null,
        ),
        (
          label: '투약 정보',
          status: dosingEntered ? '입력 완료' : '선택',
          done: dosingEntered,
          onTap: canNavigate && dateConfirmed && drugConfirmed
              ? _openDosingStep
              : null,
        ),
      ],
    );
  }

  Widget _replacePhotoMenu() => PopupMenuButton<ImageSource>(
    tooltip: '사진 바꾸기',
    enabled: !_busy,
    onSelected: _pickPhoto,
    itemBuilder: (_) => const [
      PopupMenuItem(value: ImageSource.camera, child: Text('다시 찍기')),
      PopupMenuItem(value: ImageSource.gallery, child: Text('앨범에서 선택')),
    ],
    child: const Padding(
      padding: EdgeInsets.all(AppSpacing.s12),
      child: Text('사진 바꾸기', style: TextStyle(color: AppColors.primary)),
    ),
  );

  Widget _steps(ui.Image photo) {
    final date = _parseDate(_dateText);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s20,
        0,
        AppSpacing.s20,
        AppSpacing.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?) Text(error),
          if (_ocrMessage case final message?) Text(message),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
              child: _PhotoFrame(
                child: ColoredBox(
                  color: AppColors.bgPage,
                  child: RawImage(image: photo, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (_drugs.isNotEmpty)
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _busy ? null : _showAddedDrugs,
                      child: const Text('확정한 약 보기'),
                    ),
                  ),
                ),
              _replacePhotoMenu(),
            ],
          ),
          AppButton(
            label: '처방 내역 확인',
            onPressed: _busy || date == null || _drugs.isEmpty
                ? null
                : () => _review(date),
          ),
        ],
      ),
    );
  }

  Widget _photoSource() => ListView(
    padding: const EdgeInsets.all(AppSpacing.s20),
    children: [
      Text('사진으로 처방을 추가해요', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: AppSpacing.s8),
      const Text('촬영 시 약품명과 날짜가 나오게 찍어 주세요.'),
      const SizedBox(height: AppSpacing.s12),
      const _PhotoFrame(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.s8,
            children: [
              Text('처방 안내문', style: TextStyle(fontWeight: FontWeight.w700)),
              Text('처방약품'),
              _SampleRule(width: 136),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFFFFEFA2),
                  borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    '타이레놀정500밀리그램',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              _SampleRule(width: 220),
              Text('1회 투약량 · 1일 투여횟수'),
              _SampleRule(width: 220),
              Text('복용 안내 · 날짜'),
            ],
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.s12),
      if (_busy) const LinearProgressIndicator(),
      AppButton(
        label: '사진 찍기',
        onPressed: _busy ? null : () => _pickPhoto(ImageSource.camera),
      ),
      const SizedBox(height: AppSpacing.s8),
      AppButton(
        label: '앨범에서 선택',
        kind: AppButtonKind.secondary,
        onPressed: _busy ? null : () => _pickPhoto(ImageSource.gallery),
      ),
      const SizedBox(height: AppSpacing.s12),
      Text(_error ?? '사진을 불러오지 못하면 다른 사진으로 다시 시도할 수 있어요.'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    final drugNumber = _drugs.length + 1;
    final pendingDrug = _pendingDrug;
    final field = _selectingDate ? '날짜' : '$drugNumber번 약품명';
    final date = _selectingDate ? _parseDate(_text.text) : null;
    final search = pendingDrug == null && !_selectingDate && _query.isNotEmpty
        ? ref.watch(catalogSearchProvider(_query))
        : null;
    final matches = _matchedDrugs(search?.asData?.value ?? const []);
    final candidate = matches.exact ? matches.drugs.single : _selectedDrug;
    final readyDrug = candidate != null && !_isAdded(candidate)
        ? candidate
        : null;
    final canFinishDrugSelection =
        _drugs.isNotEmpty && readyDrug == null && search?.isLoading != true;
    final footerLabel = pendingDrug != null
        ? _optionalDrugIndex! + 1 < _drugs.length
              ? '다음 약'
              : '단계 목록으로'
        : _selectingDate
        ? '날짜 확정'
        : canFinishDrugSelection
        ? '약품명 선택 완료'
        : '$drugNumber번 약 확정';
    final guidance = _ocrMessage != null
        ? '$_ocrMessage 아래에 직접 입력할 수 있어요.'
        : _selectingDate
        ? '사진에서 날짜를 선택하거나 직접 입력해 주세요.'
        : '여러 단어를 눌러 이어 붙일 수 있어요. 다시 누르면 선택이 풀리고, 길게 누르면 한 줄이 선택돼요.';

    return PopScope(
      canPop: photo == null || _showSteps,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy) return;
        FocusScope.of(context).unfocus();
        setState(_returnToSteps);
      },
      child: Scaffold(
        appBar: AppHeader(
          title: photo == null
              ? '처방전 또는 약봉투 촬영'
              : _showSteps
              ? '처방 정보 선택'
              : pendingDrug != null
              ? '${_optionalDrugIndex! + 1}번 약 추가 정보 (선택)'
              : _selectingDate
              ? '날짜 확인'
              : '$field 선택',
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (photo != null && MediaQuery.viewInsetsOf(context).bottom == 0)
                _stepProgress(),
              Expanded(
                child: photo == null
                    ? _photoSource()
                    : _showSteps
                    ? _steps(photo)
                    : _selectingDate && !_editingDate && date != null
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.s20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSpacing.s12,
                          children: [
                            Text(
                              _dateText.isEmpty ? '사진에서 찾은 날짜예요.' : '확정한 날짜예요.',
                            ),
                            Text(
                              _formatDate(date)!,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const Spacer(),
                            AppButton(
                              label: '날짜 수정',
                              kind: AppButtonKind.secondary,
                              onPressed: () =>
                                  setState(() => _editingDate = true),
                            ),
                            AppButton(
                              label: '날짜 확정',
                              onPressed: _busy
                                  ? null
                                  : () => _confirmDate(date),
                            ),
                          ],
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final keyboardOpen =
                              MediaQuery.viewInsetsOf(context).bottom > 0;
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!keyboardOpen)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.s8,
                                    ),
                                    child: Text(guidance),
                                  ),
                                SizedBox(
                                  height:
                                      constraints.maxHeight *
                                      (keyboardOpen ? .20 : .44),
                                  child: _photoPreview(
                                    photo,
                                    showControls:
                                        !keyboardOpen &&
                                        constraints.maxHeight >= 400,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.s8),
                                if (pendingDrug != null)
                                  _detailInput()
                                else
                                  _inputField(date),
                                const SizedBox(height: AppSpacing.s8),
                                Expanded(
                                  child: _busy
                                      ? const Align(
                                          alignment: Alignment.topCenter,
                                          child: LinearProgressIndicator(),
                                        )
                                      : _error != null
                                      ? Text(_error!)
                                      : _selectingDate || pendingDrug != null
                                      ? const SizedBox.shrink()
                                      : _drugResults(
                                          search,
                                          matches.drugs,
                                          readyDrug,
                                          exact: matches.exact,
                                        ),
                                ),
                                if (pendingDrug == null &&
                                    !_selectingDate &&
                                    _drugs.isNotEmpty &&
                                    !keyboardOpen)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton(
                                      onPressed: _busy ? null : _showAddedDrugs,
                                      child: Text('확정한 약 ${_drugs.length}개'),
                                    ),
                                  ),
                                if (pendingDrug != null && !keyboardOpen)
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => setState(_returnToSteps),
                                    child: const Text('투약 정보 건너뛰기'),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.s8,
                                    bottom: AppSpacing.s12,
                                  ),
                                  child: AppButton(
                                    label: footerLabel,
                                    onPressed: _busy
                                        ? null
                                        : pendingDrug != null
                                        ? _saveDrugDetails
                                        : _selectingDate
                                        ? date == null
                                              ? null
                                              : () => _confirmDate(date)
                                        : readyDrug != null
                                        ? () => _confirmDrug(readyDrug)
                                        : canFinishDrugSelection
                                        ? _openDosingStep
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.lineDefault),
          borderRadius: radius,
        ),
        child: ColoredBox(color: AppColors.bgSurface, child: child),
      ),
    );
  }
}

class _SampleRule extends StatelessWidget {
  const _SampleRule({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 4,
    decoration: BoxDecoration(
      color: AppColors.lineDefault,
      borderRadius: BorderRadius.circular(AppRadius.full),
    ),
  );
}

typedef _PhotoStep = ({
  String label,
  String status,
  bool done,
  VoidCallback? onTap,
});

class _PhotoStepProgress extends StatelessWidget {
  const _PhotoStepProgress({
    required this.active,
    required this.progress,
    required this.steps,
  });

  final int active;
  final double progress;
  final List<_PhotoStep> steps;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 440);
    final theme = Theme.of(context).textTheme;

    // Motion reference: DesignBookmark's Step Progress.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final endInset = constraints.maxWidth / (steps.length * 2);
          return Stack(
            children: [
              Positioned(
                left: endInset,
                right: endInset,
                top: 22,
                height: 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: ColoredBox(
                    color: AppColors.lineDefault,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: progress),
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: value,
                        child: const ColoredBox(color: AppColors.brandAccent),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, step) in steps.indexed)
                    Expanded(
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: step.onTap,
                          child: Semantics(
                            selected: active == index,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                children: [
                                  AnimatedScale(
                                    scale: active == index && !step.done
                                        ? 1.10
                                        : 1,
                                    duration: duration,
                                    curve: Curves.easeOutBack,
                                    child: AnimatedContainer(
                                      duration: duration,
                                      width: 32,
                                      height: 32,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: step.done
                                            ? AppColors.brandAccent
                                            : active == index
                                            ? AppColors.primary
                                            : AppColors.lineDefault,
                                      ),
                                      child: AnimatedSwitcher(
                                        duration: duration,
                                        child: step.done
                                            ? TweenAnimationBuilder<double>(
                                                key: const ValueKey('done'),
                                                tween: Tween(begin: 0, end: 1),
                                                duration: duration,
                                                curve: Curves.easeOut,
                                                builder: (context, value, _) =>
                                                    CustomPaint(
                                                      size: const Size.square(
                                                        18,
                                                      ),
                                                      painter:
                                                          _StepCheckPainter(
                                                            value,
                                                          ),
                                                    ),
                                              )
                                            : Text(
                                                '${index + 1}',
                                                key: const ValueKey('number'),
                                                style: theme.labelMedium
                                                    ?.copyWith(
                                                      color: active == index
                                                          ? AppColors.onBrand
                                                          : AppColors
                                                                .textSecondary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.s8),
                                  Text(
                                    step.label,
                                    textAlign: TextAlign.center,
                                    style: theme.labelMedium?.copyWith(
                                      color: active == index || step.done
                                          ? AppColors.textPrimary
                                          : AppColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.s4),
                                  Text(
                                    step.status,
                                    textAlign: TextAlign.center,
                                    style: theme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StepCheckPainter extends CustomPainter {
  const _StepCheckPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final check = Path()
      ..moveTo(size.width * .19, size.height * .52)
      ..lineTo(size.width * .42, size.height * .73)
      ..lineTo(size.width * .82, size.height * .29);
    final metric = check.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = AppColors.textPrimary
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_StepCheckPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

typedef _RecognizedWord = ({
  String text,
  Rect box,
  String lineText,
  int lineIndex,
});

List<_RecognizedWord> _recognizedWords(
  Map<String, Object?>? layout,
  ui.Image photo,
) {
  final lines = layout?['lines'];
  if (lines is! List) return const [];
  final width = photo.width.toDouble();
  final bounds = Rect.fromLTWH(0, 0, 1, photo.height / width);

  ({String text, Rect box})? readRegion(Object? region) {
    if (region is! Map) return null;
    final text = region['text'];
    final coords = region['bbox'];
    if (text is! String ||
        text.trim().isEmpty ||
        coords is! List ||
        coords.length != 4 ||
        coords.any((value) => value is! num || !value.isFinite)) {
      return null;
    }
    final box = Rect.fromLTRB(
      (coords[0] as num) / width,
      (coords[1] as num) / width,
      (coords[2] as num) / width,
      (coords[3] as num) / width,
    ).intersect(bounds);
    return box.isEmpty ? null : (text: text.trim(), box: box);
  }

  final words = <_RecognizedWord>[];
  for (final (lineIndex, rawLine) in lines.indexed) {
    if (rawLine is! Map) continue;
    final line = readRegion(rawLine);
    if (line == null) continue;
    final elements = rawLine['elements'];
    final start = words.length;
    if (elements is List) {
      for (final element in elements) {
        final word = readRegion(element);
        if (word == null) continue;
        words.add((
          text: word.text,
          box: word.box,
          lineText: line.text,
          lineIndex: lineIndex,
        ));
      }
    }
    if (words.length == start) {
      words.add((
        text: line.text,
        box: line.box,
        lineText: line.text,
        lineIndex: lineIndex,
      ));
    }
  }
  return words;
}

Rect _scaleBox(Rect box, double width) => Rect.fromLTRB(
  box.left * width,
  box.top * width,
  box.right * width,
  box.bottom * width,
);
