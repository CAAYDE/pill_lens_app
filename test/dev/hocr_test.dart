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

  group('색 행렬', () {
    // 행렬을 한 픽셀에 적용한다(0~255).
    List<double> apply(List<double> m, List<double> rgb) => [
      for (var row = 0; row < 3; row++)
        m[row * 5] * rgb[0] +
            m[row * 5 + 1] * rgb[1] +
            m[row * 5 + 2] * rgb[2] +
            m[row * 5 + 4],
    ];

    test('대비 1.0, 컬러는 그대로', () {
      final m = colorMatrix(
        const OcrPreprocessOptions(grayscale: false, contrast: 1.0),
      );
      expect(apply(m, [10, 128, 250]), [10, 128, 250]);
    });

    test('흑백은 세 채널이 같고, 대비를 올리면 가운데 회색은 그대로', () {
      final m = colorMatrix(const OcrPreprocessOptions(contrast: 2.0));
      final gray = apply(m, [128, 128, 128]);
      expect(gray[0], closeTo(128, 0.01));
      final dark = apply(m, [60, 60, 60]);
      expect(dark[0], closeTo(-8, 0.01), reason: '2 * 60 - 128, 화면에서는 0으로 잘린다');
      expect(dark[0], dark[1]);
      expect(dark[1], dark[2]);
    });
  });
}
