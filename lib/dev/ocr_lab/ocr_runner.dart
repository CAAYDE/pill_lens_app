// 개발용: tesseract_ocr 플러그인 호출을 한곳에 모은다.
// 05-B를 만들 때 이 파일을 lib/features 쪽 Repository로 옮길 수 있게 화면과 떼어 둔다.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tesseract_ocr/ocr_engine_config.dart';
// hOCR은 Dart API에 없어서 플러그인 내부 함수로 모델 경로를 받는다(0.6.0 기준).
// ignore: implementation_imports
import 'package:tesseract_ocr/src/io_helper.dart' as tess_io;
import 'package:tesseract_ocr/tesseract_ocr.dart';

enum OcrEngineChoice {
  tesseract('Tesseract'),

  /// iOS만. 플러그인이 iOS 16부터 언어 자동 감지로 돌린다.
  vision('Apple Vision'),
  mlKit('ML Kit (한국어)');

  const OcrEngineChoice(this.label);
  final String label;
}

enum OcrPageMode {
  automatic(3, '자동'),
  block(6, '한 덩어리'),
  line(7, '한 줄'),
  word(8, '한 단어'),
  sparse(11, '흩어진 글자'),
  rawLine(13, '한 줄 직접 읽기');

  const OcrPageMode(this.id, this.label);
  final int id;
  final String label;
}

class OcrRunResult {
  const OcrRunResult({
    required this.text,
    required this.hocr,
    required this.elapsed,
    this.layout,
  });

  final String text;

  /// Android Tesseract에서만 받는다. 그 밖에는 null.
  final String? hocr;
  final Duration elapsed;
  final Map<String, Object?>? layout;
}

/// 이 시험 화면의 hOCR 및 읽기 모드 설정은 Android에서 지원한다.
bool get hocrSupported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

const _channel = MethodChannel('pilllens/ocr_lab');

/// 모델(5.8MB)을 앱 문서 폴더로 미리 복사해 둔다. 첫 OCR이 그만큼 덜 걸린다.
Future<void> warmUpOcr() => tess_io.loadTessDataToAppDocuments(
  TesseractOcr.TESS_DATA_CONFIG,
  TesseractOcr.TESS_DATA_PATH,
);

Future<OcrRunResult> runOcr(
  String imagePath, {
  required String language,
  required OcrEngineChoice engine,
  bool withHocr = true,
  OcrPageMode pageMode = OcrPageMode.automatic,
}) async {
  final watch = Stopwatch()..start();
  if (engine == OcrEngineChoice.mlKit) {
    final layout = await _channel.invokeMapMethod<String, Object?>(
      'extractMlKitText',
      {'imagePath': imagePath},
    );
    return OcrRunResult(
      text: layout?['text'] as String? ?? '',
      layout: layout,
      hocr: null,
      elapsed: watch.elapsed,
    );
  }
  if (engine == OcrEngineChoice.tesseract && withHocr && hocrSupported) {
    // hOCR에 글자도 다 들어 있어서 한 번만 돌리고 글자는 hOCR에서 뽑는다.
    final tessData = await tess_io.loadTessDataToAppDocuments(
      TesseractOcr.TESS_DATA_CONFIG,
      TesseractOcr.TESS_DATA_PATH,
    );
    final hocr = await _channel.invokeMethod<String>('extractHocr', {
      'imagePath': imagePath,
      'tessData': tessData,
      'language': language,
      'pageMode': pageMode.id,
    });
    return OcrRunResult(text: '', hocr: hocr ?? '', elapsed: watch.elapsed);
  }
  final text = await TesseractOcr.extractText(
    imagePath,
    config: OCRConfig(
      language: language,
      engine: switch (engine) {
        OcrEngineChoice.tesseract => OCREngine.tesseract,
        OcrEngineChoice.vision => OCREngine.vision,
        OcrEngineChoice.mlKit => throw StateError('ML Kit must run natively'),
      },
    ),
  );
  return OcrRunResult(text: text, hocr: null, elapsed: watch.elapsed);
}
