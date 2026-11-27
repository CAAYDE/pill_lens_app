// 개발용: 처방전, 약봉투 사진으로 Tesseract OCR이 얼마나 읽는지 보는 시험 화면.
// 디버그 빌드에서만 마이페이지 맨 아래 링크로 들어온다. 05-B 화면이 아니다.
// 결과는 화면에만 두고 파일, 로그, 서버 어디에도 남기지 않는다(처방전에 이름, 주민번호 앞자리가 있음).
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme/app_colors.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/app_toast.dart';
import 'hocr.dart';
import 'ocr_dose_retry.dart';
import 'ocr_preprocess.dart';
import 'ocr_runner.dart';

/// 이 점수 밑의 단어는 주황으로 표시한다(x_wconf 0~100).
const _lowConfidence = 60;

class OcrLabPage extends StatefulWidget {
  const OcrLabPage({super.key});

  /// 마이페이지에서 부른다. 릴리스 빌드에서는 아무것도 하지 않는다.
  static void open(BuildContext context) {
    if (!kDebugMode) return;
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const OcrLabPage()));
  }

  @override
  State<OcrLabPage> createState() => _OcrLabPageState();
}

class _OcrLabPageState extends State<OcrLabPage> {
  final _outDir = Directory.systemTemp.createTempSync('ocr_lab_');

  String? _sourcePath;
  String _language = 'kor+eng';
  OcrPageMode _pageMode = OcrPageMode.automatic;
  OcrEngineChoice _engine = OcrEngineChoice.tesseract;
  int _shortSide = 2000;
  bool _grayscale = true;
  bool _adaptiveThreshold = false;
  bool _retryDoses = false;
  double _contrast = 1.5;
  bool _sortByPosition = false;

  bool _running = false;
  _LabResult? _result;
  String? _error;

  bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;
  bool get _usesTesseractLayout =>
      hocrSupported && _engine == OcrEngineChoice.tesseract;

  @override
  void initState() {
    super.initState();
    // 실패해도 OCR을 돌릴 때 다시 하니 여기서는 조용히 넘긴다.
    warmUpOcr().ignore();
  }

  @override
  void dispose() {
    // 손본 사진도 처방전이라 화면을 나가면 지운다.
    try {
      _outDir.deleteSync(recursive: true);
    } on FileSystemException {
      // 이미 없으면 그만.
    }
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(source: source);
      if (file == null || !mounted) return;
      setState(() {
        _sourcePath = file.path;
        _result = null;
        _error = null;
      });
    } on Exception {
      if (mounted) showAppToast(context, '사진을 가져오지 못했어요');
    }
  }

  Future<void> _run() async {
    final source = _sourcePath;
    if (source == null || _running) return;
    setState(() {
      _running = true;
      _error = null;
    });
    final previous = _result?.image.path;
    final settings = _settingsLabel();
    final pageMode = _pageMode;
    final engine = _engine;
    final language = _language;
    final retryDoses = _retryDoses;
    try {
      final image = await _stage(
        '사진 손보는 중',
        const Duration(seconds: 60),
        () => preprocessForOcr(
          source,
          OcrPreprocessOptions(
            shortSide: _shortSide,
            grayscale: _grayscale,
            contrast: _contrast,
            adaptiveThreshold: _adaptiveThreshold,
          ),
          outDir: _outDir,
        ),
      );
      final ocr = await _stage(
        '글자 읽는 중',
        const Duration(seconds: 180),
        () => runOcr(
          image.path,
          language: language,
          pageMode: pageMode,
          engine: engine,
        ),
      );
      final hocr = ocr.hocr;
      final lines = hocr == null
          ? null
          : await _stage(
              '결과 정리 중',
              const Duration(seconds: 30),
              () async => parseHocr(hocr),
            );
      List<DoseRetry>? doseRetries;
      if (retryDoses && lines != null) {
        try {
          doseRetries = await _stage(
            '함량 다시 읽는 중',
            const Duration(seconds: 30),
            () => retryOcrDoses(image, lines, _outDir),
          );
        } on Exception {
          doseRetries = const [];
        }
      }
      if (!mounted) return;
      setState(() {
        _result = _LabResult(
          doseRetries: doseRetries,
          image: image,
          ocrElapsed: ocr.elapsed,
          text: lines == null
              ? ocr.text
              : lines.map((line) => line.text).join('\n'),
          lines: lines,
          settings: settings,
        );
      });
      if (previous != null) _deleteQuietly(previous);
      // 지난 결과 사진이 메모리에 남지 않게.
      PaintingBinding.instance.imageCache.clear();
    } on TimeoutException {
      if (mounted) setState(() => _error = '「$_stageLabel」에서 시간이 너무 걸려 멈췄어요');
    } on PlatformException catch (e) {
      // 플러그인 코드(BUSY, INIT_ERROR, tessdata-*)만 보인다. 메시지에 경로가 들어 있을 수 있다.
      if (mounted) setState(() => _error = 'OCR 실패($_stageLabel): ${e.code}');
    } on Object catch (e) {
      if (mounted) {
        setState(() => _error = '실패($_stageLabel): ${e.runtimeType}');
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  /// 지금 하고 있는 단계. 버튼 아래에 보이고, 멈추면 오류 문구에 들어간다.
  String? _stageLabel;

  /// 단계 이름과 걸린 시간만 로그에 남긴다(글자 내용은 남기지 않음).
  Future<T> _stage<T>(
    String label,
    Duration limit,
    Future<T> Function() body,
  ) async {
    if (mounted) setState(() => _stageLabel = label);
    final watch = Stopwatch()..start();
    debugPrint('[ocr_lab] $label 시작');
    try {
      final result = await body().timeout(limit);
      debugPrint('[ocr_lab] $label 끝 ${watch.elapsedMilliseconds}ms');
      return result;
    } on Object catch (e) {
      debugPrint(
        '[ocr_lab] $label 실패 ${watch.elapsedMilliseconds}ms ${e.runtimeType}',
      );
      rethrow;
    }
  }

  String _settingsLabel() => [
    _engine.label,
    if (_engine != OcrEngineChoice.mlKit) _language,
    if (_usesTesseractLayout) 'PSM ${_pageMode.id} (${_pageMode.label})',
    '짧은 변 $_shortSide',
    if (_adaptiveThreshold)
      '그림자 보정 (적응형 이진화)'
    else ...[
      if (_grayscale) '흑백',
      '대비 $_contrast',
    ],
  ].join(', ');

  void _deleteQuietly(String path) {
    try {
      File(path).deleteSync();
    } on FileSystemException {
      // 무시.
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showAppToast(context, '복사했어요. 처방전 글자라 붙여넣은 뒤 지워 주세요');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final result = _result;
    return Scaffold(
      backgroundColor: AppColors.bgPage,
      appBar: const AppHeader(title: 'OCR 시험 (개발용)', bordered: true),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.s20),
          children: [
            Text('디버그 빌드에서만 보여요. 결과는 이 화면에만 있고 저장하지 않아요.', style: muted),
            const SizedBox(height: AppSpacing.s16),
            Row(
              spacing: AppSpacing.s12,
              children: [
                Expanded(
                  child: AppButton(
                    label: '앨범에서 고르기',
                    kind: AppButtonKind.secondary,
                    onPressed: _running
                        ? null
                        : () => _pick(ImageSource.gallery),
                  ),
                ),
                Expanded(
                  child: AppButton(
                    label: '찍기',
                    kind: AppButtonKind.secondary,
                    onPressed: _running
                        ? null
                        : () => _pick(ImageSource.camera),
                  ),
                ),
              ],
            ),
            if (_sourcePath case final path?) ...[
              const SizedBox(height: AppSpacing.s16),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                // 미리보기는 화면 너비만큼만 디코딩한다. 원본 그대로 두 장을 올리면
                // M20 GPU 메모리가 모자라 화면 전체가 하얗게 된다.
                child: Image.file(
                  File(result?.image.path ?? path),
                  height: 220,
                  fit: BoxFit.contain,
                  cacheWidth:
                      (MediaQuery.sizeOf(context).width *
                              MediaQuery.devicePixelRatioOf(context))
                          .round(),
                ),
              ),
              if (result != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s4),
                  child: Text('OCR에 넣은 사진', style: muted),
                ),
            ],
            const SizedBox(height: AppSpacing.s20),
            _Section(
              title: '설정',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.s12,
                children: [
                  if (_isIos || hocrSupported)
                    _Choice<OcrEngineChoice>(
                      label: '엔진',
                      value: _engine,
                      options: {
                        OcrEngineChoice.tesseract:
                            OcrEngineChoice.tesseract.label,
                        if (_isIos)
                          OcrEngineChoice.vision: OcrEngineChoice.vision.label,
                        if (hocrSupported)
                          OcrEngineChoice.mlKit: OcrEngineChoice.mlKit.label,
                      },
                      onChanged: (v) => setState(() => _engine = v),
                    ),
                  if (_engine != OcrEngineChoice.mlKit)
                    _Choice<String>(
                      label: '언어',
                      value: _language,
                      options: const {
                        'kor+eng': '한국어 우선',
                        'eng+kor': '영어 우선',
                        'kor': '한국어만',
                      },
                      onChanged: (v) => setState(() => _language = v),
                    ),
                  if (_usesTesseractLayout)
                    _Choice<OcrPageMode>(
                      label: '읽기 모드 (PSM)',
                      value: _pageMode,
                      options: {
                        for (final mode in OcrPageMode.values)
                          mode: '${mode.id} · ${mode.label}',
                      },
                      onChanged: (v) => setState(() => _pageMode = v),
                    ),
                  if (_usesTesseractLayout)
                    _SwitchRow(
                      title: '함량 다시 읽기 (실험)',
                      subtitle: '약품명 뒤 숫자가 깨진 부분을 한 줄로 다시 읽어요.',
                      value: _retryDoses,
                      onChanged: (v) => setState(() => _retryDoses = v),
                    ),
                  // 원본(1300만 화소)은 M20에서 화면이 하얗게 돼서 뺐다. 3000이 상한.
                  _Choice<int>(
                    label: '크기(짧은 변)',
                    value: _shortSide,
                    options: const {
                      1500: '1500',
                      2000: '2000',
                      2500: '2500',
                      3000: '3000',
                    },
                    onChanged: (v) => setState(() => _shortSide = v),
                  ),
                  _SwitchRow(
                    title: '그림자 보정 (적응형 이진화)',
                    subtitle: '주변 밝기를 기준으로 글자와 배경을 구분해요.',
                    value: _adaptiveThreshold,
                    onChanged: (v) => setState(() => _adaptiveThreshold = v),
                  ),
                  if (!_adaptiveThreshold) ...[
                    _Choice<double>(
                      label: '대비',
                      value: _contrast,
                      options: {1.0: '그대로', 1.5: '1.5배', 2.0: '2배'},
                      onChanged: (v) => setState(() => _contrast = v),
                    ),
                    _SwitchRow(
                      title: '흑백으로 바꾸기',
                      value: _grayscale,
                      onChanged: (v) => setState(() => _grayscale = v),
                    ),
                  ],
                  if (!_usesTesseractLayout)
                    Text('이 엔진의 결과는 텍스트로 표시해요.', style: muted),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            AppButton(
              label: _sourcePath == null ? '사진을 먼저 골라 주세요' : 'OCR 돌리기',
              loading: _running,
              onPressed: _sourcePath == null ? null : _run,
            ),
            if (_running && _stageLabel != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                '$_stageLabel...',
                style: muted,
                textAlign: TextAlign.center,
              ),
            ],
            if (_error case final error?) ...[
              const SizedBox(height: AppSpacing.s12),
              Text(
                error,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.error),
              ),
            ],
            if (result != null) ...[
              const SizedBox(height: AppSpacing.s20),
              _Section(
                title: '결과',
                // 앱 테마의 TextButton은 가로로 꽉 차서(Size.fromHeight) Row 안에서는
                // 너비가 무한대가 된다. 여기서만 최소 크기를 풀어 준다.
                trailing: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => _copy(result.text),
                  child: const Text('글자 복사'),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.s8,
                  children: [
                    Text(result.settings, style: muted),
                    Text(result.summary, style: textTheme.bodyMedium),
                    if (result.doseRetries case final retries?) ...[
                      const Text('함량 재인식 후보'),
                      if (retries.isEmpty) Text('확인할 후보가 없어요.', style: muted),
                      for (final retry in retries) ...[
                        Text(
                          '${retry.original} → ${retry.recognized ?? '다시 읽지 못함'}',
                        ),
                        for (final crop in retry.crops) ...[
                          Text(
                            '${crop.label} · '
                            '${crop.text?.isNotEmpty == true ? crop.text : '읽은 글자 없음'}',
                            style: muted,
                          ),
                          Image.memory(
                            crop.png,
                            height: 72,
                            fit: BoxFit.contain,
                            alignment: Alignment.centerLeft,
                          ),
                        ],
                      ],
                    ],
                    if (result.lines != null)
                      _SwitchRow(
                        title: '위에서부터 줄 순서로 보기',
                        subtitle: '표의 같은 행이 붙어 나오는지 볼 때',
                        value: _sortByPosition,
                        onChanged: (v) => setState(() => _sortByPosition = v),
                      ),
                    const Divider(color: AppColors.lineDefault),
                    if (result.lines case final lines?)
                      for (final line in _ordered(lines)) _LineView(line: line)
                    else
                      SelectableText(
                        result.text.isEmpty ? '(읽은 글자 없음)' : result.text,
                        style: textTheme.bodyMedium,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<HocrLine> _ordered(List<HocrLine> lines) {
    if (!_sortByPosition) return lines;
    return [...lines]..sort((a, b) {
      final dy = a.box.center.dy - b.box.center.dy;
      // 줄 높이 절반 안쪽이면 같은 행으로 보고 왼쪽부터.
      if (dy.abs() < a.box.height / 2) return a.box.left.compareTo(b.box.left);
      return dy.sign.toInt();
    });
  }
}

class _LabResult {
  const _LabResult({
    required this.image,
    required this.ocrElapsed,
    required this.text,
    required this.lines,
    required this.settings,
    required this.doseRetries,
  });

  final PreprocessedImage image;
  final Duration ocrElapsed;
  final String text;
  final List<HocrLine>? lines;
  final String settings;
  final List<DoseRetry>? doseRetries;

  String get summary {
    final parts = [
      '${image.width}x${image.height}',
      '전처리 ${image.elapsed.inMilliseconds}ms',
      'OCR ${ocrElapsed.inMilliseconds}ms',
    ];
    if (lines case final lines?) {
      final scores = [
        for (final line in lines)
          for (final word in line.words) ?word.confidence,
      ];
      parts.add('줄 ${lines.length}개, 단어 ${scores.length}개');
      if (scores.isNotEmpty) {
        final mean = scores.reduce((a, b) => a + b) / scores.length;
        final low = scores.where((c) => c < _lowConfidence).length;
        parts.add('평균 점수 ${mean.toStringAsFixed(0)}, $_lowConfidence 미만 $low개');
      }
    }
    return parts.join(' / ');
  }
}

class _LineView extends StatelessWidget {
  const _LineView({required this.line});

  final HocrLine line;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: SelectableText.rich(
        TextSpan(
          children: [
            for (final (i, word) in line.words.indexed) ...[
              if (i > 0 && line.hasSpaceBefore(i)) const TextSpan(text: ' '),
              TextSpan(
                text: word.text,
                style: (word.confidence ?? 100) < _lowConfidence
                    ? style.copyWith(
                        color: AppColors.caution,
                        decoration: TextDecoration.underline,
                      )
                    : style,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        border: Border.all(color: AppColors.lineDefault),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          child,
        ],
      ),
    );
  }
}

/// SwitchListTile은 흰 바탕 상자 안에서 경고가 나서(잉크가 가려짐) 직접 만든다.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      spacing: AppSpacing.s12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.bodyLarge),
              if (subtitle case final subtitle?)
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.s4,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s4,
          children: [
            for (final MapEntry(:key, value: text) in options.entries)
              ChoiceChip(
                label: Text(text),
                selected: key == value,
                onSelected: (_) => onChanged(key),
              ),
          ],
        ),
      ],
    );
  }
}
