import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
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

enum _OptionalDrugStep {
  effect('약효'),
  dosing('투약 정보');

  const _OptionalDrugStep(this.label);
  final String label;

  Iterable<_OptionalDrugField> get fields =>
      _OptionalDrugField.values.where((field) => field.step == this);
}

enum _OptionalDrugField {
  effect(_OptionalDrugStep.effect, '약효', 200),
  oneDose(_OptionalDrugStep.dosing, '1회 투약량', 20, example: '예: 0.5'),
  dailyDoses(_OptionalDrugStep.dosing, '1일 투여횟수', 20, example: '예: 3회'),
  totalDosingDays(_OptionalDrugStep.dosing, '총 투약일수', 20, example: '예: 3일');

  const _OptionalDrugField(
    this.step,
    this.label,
    this.maxLength, {
    this.example,
  });

  final _OptionalDrugStep step;
  final String label;
  final int maxLength;
  final String? example;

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
  _OptionalDrugField _initialDetailField = _OptionalDrugField.effect;
  _OptionalDrugField _detailField = _OptionalDrugField.effect;
  bool _showSteps = false;
  bool _manualQuery = false;
  Timer? _searchDebounce;
  String _query = '';
  bool _attempted = false;
  bool _allowInput = false;
  ui.Image? _photo;
  _HighlightStroke? _selection;
  bool _busy = false;
  bool _selectingDate = false;
  String _dateText = '';
  String? _error;
  _HighlightStroke? _draftStroke;
  final _pointers = <int, Offset>{};
  bool _moveMode = false;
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
        _moveMode = false;
        _zoom = 1;
        _photoOffset = Offset.zero;
        _pointers.clear();
        _draftStroke = null;
        _drugs.clear();
        _optionalDrugIndex = null;
        _detailValues.clear();
        _showSteps = true;
        _resetSelection();
        _dateText = '';
        _selectingDate = false;
      });
      previous?.dispose();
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

  Future<void> _readSelection(ui.Image photo, _HighlightStroke stroke) async {
    final scale = photo.width.toDouble();
    final path = stroke.pathAtScale(scale);
    final brushWidth = stroke.width * scale;
    final bounds = path.getBounds().inflate(brushWidth / 2 + 8);
    final photoBounds = Rect.fromLTWH(0, 0, scale, photo.height.toDouble());
    final clipped = bounds.intersect(photoBounds);
    final crop = Rect.fromLTRB(
      clipped.left.floorToDouble(),
      clipped.top.floorToDouble(),
      clipped.right.ceilToDouble(),
      clipped.bottom.ceilToDouble(),
    );
    FocusScope.of(context).unfocus();
    _searchDebounce?.cancel();
    setState(() {
      _busy = true;
      _error = null;
      _draftStroke = null;
      _selection = stroke;
      _allowInput = _allowInput || _attempted;
      _attempted = true;
      _selectedDrug = null;
      _manualQuery = false;
      _query = '';
      if (_pendingDrug == null) _text.clear();
    });

    Directory? temporary;
    try {
      final recorder = ui.PictureRecorder();
      final destination = Offset.zero & crop.size;
      final canvas = Canvas(recorder);
      canvas.drawRect(destination, Paint()..color = Colors.white);
      canvas.saveLayer(destination, Paint());
      canvas.drawPath(
        path.shift(-crop.topLeft),
        _highlightPaint(brushWidth, Colors.black),
      );
      // Source-in keeps the photo only where the brush deposited its mask.
      canvas.drawImageRect(
        photo,
        crop,
        destination,
        Paint()..blendMode = BlendMode.srcIn,
      );
      canvas.restore();
      final picture = recorder.endRecording();
      final ui.Image cropped;
      try {
        cropped = await picture.toImage(
          crop.width.toInt(),
          crop.height.toInt(),
        );
      } finally {
        picture.dispose();
      }
      final ByteData? png;
      try {
        png = await cropped.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        cropped.dispose();
      }
      if (png == null) throw StateError('Could not encode the selected area');
      if (!mounted) return;

      temporary = await Directory.systemTemp.createTemp('prescription_crop_');
      final file = await File('${temporary.path}/selection.png').writeAsBytes(
        png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      );
      if (!mounted) return;
      final ocr = await runOcr(
        file.path,
        language: 'kor+eng',
        engine: OcrEngineChoice.mlKit,
      );
      if (!mounted) return;
      final value = ocr.text.trim();
      setState(() {
        if (_pendingDrug != null) {
          if (value.isEmpty) {
            _error = _retryMessage;
          } else {
            _text.text = value;
          }
        } else if (_selectingDate) {
          final date = _parseDate(value);
          _text.text = _formatDate(date) ?? (_allowInput ? value : '');
          if (date == null) _error = _retryMessage;
        } else {
          _query = _searchQuery(value);
          if (_allowInput) _text.text = _query;
          if (_query.isEmpty) _error = _retryMessage;
        }
      });
    } on Object {
      if (mounted) setState(() => _error = _retryMessage);
    } finally {
      try {
        await temporary?.delete(recursive: true);
      } on FileSystemException {
        // The temporary directory may have already been cleared.
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _retryMessage => _pendingDrug != null
      ? '글자를 읽지 못했어요. 다시 칠하거나 직접 입력해 주세요.'
      : _selectingDate
      ? '날짜를 읽지 못했어요. 날짜를 다시 칠해 주세요.'
      : '약품명을 읽지 못했어요. 약품명을 다시 칠해 주세요.';

  String _searchQuery(String value) => value
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .characters
      .take(_maxQueryLength)
      .join();

  void _resetSelection() {
    _searchDebounce?.cancel();
    _attempted = false;
    _allowInput = false;
    _selectedDrug = null;
    _manualQuery = false;
    _query = '';
    _selection = null;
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
        _OptionalDrugField.effect => drug.effect,
        _OptionalDrugField.oneDose => drug.dosePerTime,
        _OptionalDrugField.dailyDoses => drug.timesPerDay?.toString(),
        _OptionalDrugField.totalDosingDays => drug.days?.toString(),
      };

  void _openOptionalStep(_OptionalDrugStep step) {
    if (_drugs.isEmpty) return;
    setState(() {
      _initialDetailField = step.fields.first;
      _showSteps = false;
      _loadOptionalDrug(0);
    });
  }

  void _loadOptionalDrug(int index) {
    _resetSelection();
    _optionalDrugIndex = index;
    _detailField = _initialDetailField;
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
      _selection = null;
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
          _selection = null;
          _error = error;
          return;
        }
      }
      final dailyDoses = _detailValues[_OptionalDrugField.dailyDoses];
      final totalDosingDays = _detailValues[_OptionalDrugField.totalDosingDays];
      _drugs[index] = PrescribedDrug(
        name: drug.name,
        itemSeq: drug.itemSeq,
        effect: _detailValues[_OptionalDrugField.effect],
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
      _text.text = _dateText;
      _attempted = _dateText.isNotEmpty;
    });
  }

  void _confirmDate(DateTime date) {
    FocusScope.of(context).unfocus();
    setState(() {
      _dateText = _formatDate(date)!;
      _returnToSteps();
    });
  }

  void _returnToSteps() {
    _optionalDrugIndex = null;
    _detailValues.clear();
    _selectingDate = false;
    _showSteps = true;
    _resetSelection();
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
    if (_moveMode) {
      setState(
        () => _zoomPhoto(
          factor: 1,
          from: previous,
          to: position,
          base: base,
          viewport: viewport,
        ),
      );
      return;
    }
    final draft = _draftStroke;
    if (draft == null) return;
    setState(() {
      _draftStroke = _HighlightStroke(
        width: draft.width,
        points: [
          ...draft.points,
          (position - base.topLeft - _photoOffset) / _zoom,
        ],
      );
    });
  }

  Widget _photoPreview(ui.Image photo) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final photoSize = Size(photo.width.toDouble(), photo.height.toDouble());
        final fitted = applyBoxFit(BoxFit.contain, photoSize, size).destination;
        final width = fitted.width;
        final viewport = Offset.zero & (size / width);
        final base = Alignment.center.inscribe(fitted / width, viewport);
        final imageRect = (base.topLeft + _photoOffset) & (base.size * _zoom);
        final stroke = _draftStroke ?? _selection;

        void zoomAtCenter(double factor) => setState(
          () => _zoomPhoto(
            factor: factor,
            from: viewport.center,
            to: viewport.center,
            base: base,
            viewport: viewport,
          ),
        );

        return Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) {
                if (_busy) return;
                final position = event.localPosition / width;
                _pointers[event.pointer] = position;
                setState(() {
                  _draftStroke =
                      !_moveMode &&
                          _pointers.length == 1 &&
                          imageRect.contains(position)
                      ? _HighlightStroke(
                          width: 14 / (width * _zoom),
                          points: [(position - imageRect.topLeft) / _zoom],
                        )
                      : null;
                });
              },
              onPointerMove: (event) => _movePointer(
                event.pointer,
                event.localPosition / width,
                base,
                viewport,
              ),
              onPointerUp: (event) {
                if (_pointers.remove(event.pointer) == null) return;
                final draft = _draftStroke;
                if (draft != null && draft.points.length > 1) {
                  unawaited(_readSelection(photo, draft));
                } else {
                  setState(() => _draftStroke = null);
                }
              },
              onPointerCancel: (event) {
                if (_pointers.remove(event.pointer) != null) {
                  setState(() => _draftStroke = null);
                }
              },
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
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RawImage(image: photo, fit: BoxFit.fill),
                            if (stroke != null)
                              CustomPaint(painter: _HighlightPainter(stroke)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: Material(
                color: AppColors.bgSurface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: _moveMode ? '형광펜 모드로 전환' : '사진 이동 모드로 전환',
                      isSelected: _moveMode,
                      icon: const Icon(Icons.pan_tool_outlined),
                      selectedIcon: const Icon(
                        Icons.pan_tool,
                        color: AppColors.primary,
                      ),
                      onPressed: _busy || _pointers.isNotEmpty
                          ? null
                          : () => setState(() => _moveMode = !_moveMode),
                    ),
                    PopupMenuButton<ImageSource>(
                      tooltip: '사진 바꾸기',
                      enabled: !_busy,
                      onSelected: _pickPhoto,
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: ImageSource.camera,
                          child: Text('다시 찍기'),
                        ),
                        PopupMenuItem(
                          value: ImageSource.gallery,
                          child: Text('앨범에서 선택'),
                        ),
                      ],
                    ),
                    IconButton(
                      tooltip: '사진 축소',
                      icon: const Icon(Icons.zoom_out),
                      onPressed: _busy || _zoom <= 1
                          ? null
                          : () => zoomAtCenter(1 / 1.5),
                    ),
                    IconButton(
                      tooltip: '사진 확대',
                      icon: const Icon(Icons.zoom_in),
                      onPressed: _busy || _zoom >= 5
                          ? null
                          : () => zoomAtCenter(1.5),
                    ),
                  ],
                ),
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
            ? '약품명을 찾지 못했어요. 이름을 바꿔 검색하거나 다시 칠해 주세요.'
            : '약품명을 확인하지 못했어요. 다시 칠해 주세요.',
      );
    }
    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: matches.length + (exact ? 0 : 1),
      separatorBuilder: (_, _) => const Divider(height: 1),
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
          contentPadding: EdgeInsets.zero,
          title: Text(item.name),
          subtitle: added ? const Text('이미 확정한 약이에요.') : null,
          selected: selected,
          enabled: !added,
          trailing: selected ? const Icon(Icons.check) : null,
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
        ? (_) => setState(() => _error = null)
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
        onChanged: (_) => setState(() => _error = null),
        decoration: InputDecoration(
          labelText: _detailField.label,
          hintText: _detailField.example ?? '사진에서 칠하거나 직접 입력',
        ),
      ),
    ],
  );

  Widget _stepRow({
    required int number,
    required String label,
    required String status,
    required bool requiredStep,
    required VoidCallback? onTap,
  }) {
    final color = requiredStep ? AppColors.primary : AppColors.textSecondary;
    return Material(
      color: requiredStep ? AppColors.brandSurface : AppColors.bgPage,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: requiredStep ? AppColors.primaryTint : AppColors.lineDefault,
        ),
      ),
      child: ListTile(
        enabled: onTap != null,
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: requiredStep
              ? AppColors.primary
              : AppColors.lineDefault,
          foregroundColor: requiredStep
              ? AppColors.onBrand
              : AppColors.textSecondary,
          child: Text('$number'),
        ),
        title: Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(status),
        trailing: Icon(Icons.chevron_right, color: color),
      ),
    );
  }

  Widget _steps() {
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
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
              children: [
                if (_busy) const LinearProgressIndicator(),
                if (_error case final error?) Text(error),
                _stepRow(
                  number: 1,
                  label: '약품명 선택',
                  status: _drugs.isEmpty ? '필수' : '필수 · ${_drugs.length}개 확정',
                  requiredStep: true,
                  onTap: _busy ? null : _openDrugSelection,
                ),
                if (_drugs.isNotEmpty)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : _showAddedDrugs,
                      child: const Text('확정한 약 보기'),
                    ),
                  ),
                for (final (index, step)
                    in _OptionalDrugStep.values.indexed) ...[
                  const SizedBox(height: AppSpacing.s8),
                  _stepRow(
                    number: index + 2,
                    label: step.label,
                    status:
                        _drugs.any(
                          (drug) => step.fields.any(
                            (field) => _detailValue(drug, field) != null,
                          ),
                        )
                        ? '선택 · 정보 있음'
                        : '선택',
                    requiredStep: false,
                    onTap: _busy || _drugs.isEmpty
                        ? null
                        : () => _openOptionalStep(step),
                  ),
                ],
                const SizedBox(height: AppSpacing.s8),
                _stepRow(
                  number: _OptionalDrugStep.values.length + 2,
                  label: '날짜 선택',
                  status: date == null ? '필수' : '필수 · ${_formatDate(date)}',
                  requiredStep: true,
                  onTap: _busy ? null : _showDate,
                ),
                const SizedBox(height: AppSpacing.s8),
                Align(
                  alignment: Alignment.centerRight,
                  child: PopupMenuButton<ImageSource>(
                    tooltip: '사진 바꾸기',
                    enabled: !_busy,
                    onSelected: _pickPhoto,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: ImageSource.camera,
                        child: Text('다시 찍기'),
                      ),
                      PopupMenuItem(
                        value: ImageSource.gallery,
                        child: Text('앨범에서 선택'),
                      ),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.all(AppSpacing.s12),
                      child: Text(
                        '사진 바꾸기',
                        style: TextStyle(color: AppColors.primary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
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
    final guidance = _moveMode
        ? '드래그해 사진을 옮겨 주세요.'
        : pendingDrug != null
        ? '${pendingDrug.name} · 사진에서 ${_detailField.label}을 칠해 주세요.'
        : _attempted
        ? '원하는 결과가 나오지 않으면 다시 칠해 주세요.'
        : _selectingDate
        ? '날짜 글자를 칠해 주세요.'
        : _drugs.isEmpty
        ? '1번 약 글자를 칠해 주세요.'
        : '다음 약을 칠하거나 약품명 선택을 완료해 주세요.';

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
              : '$field 하이라이트',
        ),
        body: SafeArea(
          child: photo == null
              ? Padding(
                  padding: const EdgeInsets.all(AppSpacing.s20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.s8,
                    children: [
                      if (_busy) const LinearProgressIndicator(),
                      if (_error case final error?) Text(error),
                      AppButton(
                        label: '사진 찍기',
                        onPressed: _busy
                            ? null
                            : () => _pickPhoto(ImageSource.camera),
                      ),
                      AppButton(
                        label: '앨범에서 선택',
                        kind: AppButtonKind.secondary,
                        onPressed: _busy
                            ? null
                            : () => _pickPhoto(ImageSource.gallery),
                      ),
                    ],
                  ),
                )
              : _showSteps
              ? _steps()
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
                            child: _photoPreview(photo),
                          ),
                          const SizedBox(height: AppSpacing.s8),
                          if (pendingDrug != null)
                            _detailInput()
                          else if (_allowInput)
                            _inputField(date),
                          if (_allowInput || pendingDrug != null)
                            const SizedBox(height: AppSpacing.s8),
                          Expanded(
                            child: _busy
                                ? const Align(
                                    alignment: Alignment.topCenter,
                                    child: LinearProgressIndicator(),
                                  )
                                : _error != null
                                ? Text(_error!)
                                : _selectingDate
                                ? Text(
                                    date != null && !_allowInput
                                        ? '인식한 날짜 ${_formatDate(date)}'
                                        : '',
                                  )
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
                                  ? () {
                                      FocusScope.of(context).unfocus();
                                      setState(_returnToSteps);
                                    }
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _HighlightStroke {
  const _HighlightStroke({required this.width, required this.points});

  // Both axes are relative to image width so the brush stays circular.
  final double width;
  final List<Offset> points;

  Path pathAtScale(double scale) {
    final first = points.first * scale;
    final path = Path()..moveTo(first.dx, first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx * scale, point.dy * scale);
    }
    return path;
  }
}

Paint _highlightPaint(double width, Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

class _HighlightPainter extends CustomPainter {
  const _HighlightPainter(this.stroke);

  final _HighlightStroke stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      stroke.pathAtScale(size.width),
      _highlightPaint(stroke.width * size.width, const Color(0x80FFEB3B)),
    );
  }

  @override
  bool shouldRepaint(_HighlightPainter oldDelegate) =>
      oldDelegate.stroke != stroke;
}
