import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/dev/ocr_lab/hocr.dart';
import 'package:pilllens/dev/ocr_lab/ocr_preprocess.dart';

// Tesseract 4.x가 내는 hOCR 모양(줄여서). 약 이름은 지어낸 예시.
const _sample = '''
<div class='ocr_page' id='page_1' title='image ""; bbox 0 0 1000 800; ppageno 0'>
 <div class='ocr_carea' id='block_1_1' title="bbox 40 50 900 160">
  <p class='ocr_par' id='par_1_1' lang='kor' title="bbox 40 50 900 160">
   <span class='ocr_line' id='line_1_1' title="bbox 40 50 600 90; baseline 0 -8; x_size 40">
    <span class='ocrx_word' id='word_1_1a' title='bbox 40 50 80 90; x_wconf 91'>가</span>
    <span class='ocrx_word' id='word_1_1b' title='bbox 82 50 120 90; x_wconf 91'>나</span>
    <span class='ocrx_word' id='word_1_1c' title='bbox 122 50 160 90; x_wconf 91'>다</span>
    <span class='ocrx_word' id='word_1_1d' title='bbox 162 50 200 90; x_wconf 91'>정</span>
    <span class='ocrx_word' id='word_1_2' title='bbox 230 52 360 90; x_wconf 47'><strong>10mg</strong></span>
   </span>
   <span class='ocr_line' id='line_1_2' title="bbox 40 120 900 160; baseline 0 -8; x_size 40">
    <span class='ocrx_word' id='word_1_3' title='bbox 40 120 120 160; x_wconf 88'>1&amp;2</span>
    <span class='ocrx_word' id='word_1_4' title='bbox 140 120 200 160; x_wconf 80'> </span>
   </span>
   <span class='ocr_line' id='line_1_3' title="bbox 40 170 90 190">
    <span class='ocrx_word' id='word_1_5' title='bbox 40 170 90 190; x_wconf 10'>  </span>
   </span>
  </p>
 </div>
</div>
''';

void main() {
  test('hOCR에서 줄, 단어, 위치, 점수를 읽는다', () {
    final lines = parseHocr(_sample);

    expect(lines, hasLength(2), reason: '글자 없는 줄은 뺀다');
    // 실제 Tesseract 한국어처럼 글자마다 단어로 나와도, 붙은 글자는 붙여 읽는다.
    expect(lines[0].text, '가나다정 10mg');
    expect(lines[0].box.top, 50);
    expect(lines[0].box.right, 600);
    expect(lines[0].words[4].confidence, 47);
    expect(lines[0].words[4].box.left, 230);
    expect(lines[1].text, '1&2', reason: '엔티티를 풀고 빈 단어는 뺀다');
  });

  test('빈 문자열이면 빈 목록', () {
    expect(parseHocr(''), isEmpty);
  });

  group('대비', () {
    test('가운데 회색은 그대로, 양 끝은 0과 255로 자른다', () {
      expect(adjustContrast(128, 2), 128);
      expect(adjustContrast(60, 2), 0, reason: '2 * (60 - 128) + 128 = -8');
      expect(adjustContrast(200, 2), 255);
      expect(adjustContrast(77, 1), 77);
    });
  });

  group('BMP', () {
    // 3x2 RGBA: 윗줄 빨강, 초록, 파랑 / 아랫줄 흰색, 검정, 회색(128).
    final rgba = Uint8List.fromList([
      255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, //
      255, 255, 255, 255, 0, 0, 0, 255, 128, 128, 128, 255, //
    ]);

    int u32(Uint8List b, int at) =>
        ByteData.sublistView(b).getUint32(at, Endian.little);

    test('흑백은 8비트 팔레트, 행은 4바이트로 맞추고 아래 행부터', () {
      final bmp = encodeAdjustedBmp(rgba, 3, 2, grayscale: true, contrast: 1);
      const offset = 14 + 40 + 1024;
      expect(String.fromCharCodes(bmp.sublist(0, 2)), 'BM');
      expect(u32(bmp, 2), bmp.length);
      expect(u32(bmp, 10), offset);
      expect(ByteData.sublistView(bmp).getUint16(28, Endian.little), 8);
      expect(bmp.length, offset + 4 * 2, reason: '한 행 3바이트를 4로 채움');
      // 첫 저장 행 = 아랫줄(흰, 검, 회).
      expect(bmp.sublist(offset, offset + 3), [255, 0, 128]);
      // 둘째 저장 행 = 윗줄. 빨강 76, 초록 149, 파랑 28 근처.
      expect(bmp[offset + 4], closeTo(76, 1));
      expect(bmp[offset + 5], closeTo(149, 1));
      expect(bmp[offset + 6], closeTo(28, 1));
    });

    test('적응형 이진화는 밝기가 다른 배경에서도 어두운 글자를 남긴다', () {
      const width = 40;
      final pixels = Uint8List(width * 4);
      for (var x = 0; x < width; x++) {
        final background = x < 20 ? 110 : 220;
        final value = x == 8 || x == 31 ? background - 35 : background;
        pixels.setRange(x * 4, x * 4 + 4, [value, value, value, 255]);
      }

      final bmp = encodeAdjustedBmp(
        pixels,
        width,
        1,
        grayscale: false,
        contrast: 1,
        adaptiveThreshold: true,
      );
      final offset = u32(bmp, 10);
      expect(bmp[offset + 7], 255);
      expect(bmp[offset + 8], 0);
      expect(bmp[offset + 30], 255);
      expect(bmp[offset + 31], 0);
    });

    test('컬러는 24비트 BGR', () {
      final bmp = encodeAdjustedBmp(rgba, 3, 2, grayscale: false, contrast: 1);
      const offset = 14 + 40;
      expect(ByteData.sublistView(bmp).getUint16(28, Endian.little), 24);
      expect(bmp.length, offset + 12 * 2);
      // 둘째 저장 행(윗줄) 첫 픽셀 빨강 = B0 G0 R255.
      expect(bmp.sublist(offset + 12, offset + 15), [0, 0, 255]);
    });
  });
}
