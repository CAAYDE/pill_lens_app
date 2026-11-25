// 개발용: Tesseract hOCR 출력에서 줄, 단어, 위치, 신뢰도를 읽는다.
// 처방전 표를 줄과 칸으로 나눌 수 있는지 보려고 만든 것이라 hOCR 전체를 다루지는 않는다.
import 'dart:ui' show Rect;

class HocrWord {
  const HocrWord({
    required this.text,
    required this.box,
    required this.confidence,
  });

  final String text;
  final Rect box;

  /// Tesseract가 준 0~100 점수(x_wconf). 없으면 null.
  final int? confidence;
}

class HocrLine {
  const HocrLine({required this.box, required this.words});

  final Rect box;
  final List<HocrWord> words;

  /// Tesseract 한국어는 글자 하나하나를 단어로 내서, 사이가 벌어진 곳에만 공백을 넣는다.
  String get text {
    final buffer = StringBuffer();
    for (final (i, word) in words.indexed) {
      if (i > 0 && hasSpaceBefore(i)) buffer.write(' ');
      buffer.write(word.text);
    }
    return buffer.toString();
  }

  /// [index]번 단어 앞이 줄 높이의 절반보다 벌어졌으면 띄어 쓴 것으로 본다.
  bool hasSpaceBefore(int index) =>
      words[index].box.left - words[index - 1].box.right > box.height * 0.5;
}

final _lineStart = RegExp(
  r'''<span\s+class=['"]ocr_(?:line|caption|textfloat|header)['"][^>]*title=['"]([^'"]*)['"]''',
);
final _word = RegExp(
  r'''<span\s+class=['"]ocrx_word['"][^>]*title=['"]([^'"]*)['"][^>]*>(.*?)</span>''',
  dotAll: true,
);
final _bbox = RegExp(r'bbox (\d+) (\d+) (\d+) (\d+)');
final _wconf = RegExp(r'x_wconf (\d+)');
final _tag = RegExp(r'<[^>]+>');

/// hOCR 문자열을 줄 목록으로 바꾼다. 단어가 없는 줄은 뺀다.
List<HocrLine> parseHocr(String hocr) {
  final starts = _lineStart.allMatches(hocr).toList();
  final lines = <HocrLine>[];
  for (var i = 0; i < starts.length; i++) {
    final box = _parseBox(starts[i].group(1)!);
    if (box == null) continue;
    final end = i + 1 < starts.length ? starts[i + 1].start : hocr.length;
    final words = <HocrWord>[];
    for (final match in _word.allMatches(hocr.substring(starts[i].end, end))) {
      final wordBox = _parseBox(match.group(1)!);
      final text = _decodeEntities(match.group(2)!.replaceAll(_tag, '')).trim();
      if (wordBox == null || text.isEmpty) continue;
      final conf = _wconf.firstMatch(match.group(1)!)?.group(1);
      words.add(
        HocrWord(
          text: text,
          box: wordBox,
          confidence: conf == null ? null : int.parse(conf),
        ),
      );
    }
    if (words.isNotEmpty) lines.add(HocrLine(box: box, words: words));
  }
  return lines;
}

Rect? _parseBox(String title) {
  final match = _bbox.firstMatch(title);
  if (match == null) return null;
  final v = [for (var i = 1; i <= 4; i++) double.parse(match.group(i)!)];
  return Rect.fromLTRB(v[0], v[1], v[2], v[3]);
}

String _decodeEntities(String text) => text
    .replaceAllMapped(
      RegExp(r'&#(x?)([0-9a-fA-F]+);'),
      (m) => String.fromCharCode(
        int.parse(m.group(2)!, radix: m.group(1)!.isEmpty ? 10 : 16),
      ),
    )
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');
