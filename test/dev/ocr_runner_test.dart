import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/dev/ocr_lab/ocr_runner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('pilllens/ocr_lab');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('$platform 처방 OCR은 같은 한국어 ML Kit 채널을 사용한다', () async {
      debugDefaultTargetPlatformOverride = platform;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'extractMlKitText');
        expect(call.arguments, {'imagePath': '/test/original.jpg'});
        return {
          'text': '베포탄정',
          'lines': <dynamic>[],
          'imageWidth': 100,
          'imageHeight': 200,
        };
      });
      final result = await runOcr('/test/original.jpg', language: 'kor+eng', engine: OcrEngineChoice.mlKit);
      expect(result.text, '베포탄정');
      expect(result.layout?['imageWidth'], 100);
    });
  }
}
