import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../core/ocr/ocr_runner.dart';
import 'hocr.dart';
import 'ocr_preprocess.dart';

typedef DoseCrop = ({String label, Uint8List png, String? text});
typedef DoseRetry = ({
  String original,
  String? recognized,
  List<DoseCrop> crops,
});

final _suspectDose = RegExp(
  r'[가-힣]{2,}(?:정|캡슐|서방정)\s*(\d+(?:[.,]\d+)?\s*[a-zA-Z]{0,3})(?=$|[^a-zA-Z\d])',
);
final _validDose = RegExp(
  r'^\d+(?:[.,]\d+)?\s*(?:mg|mcg|μg|ug|g|mL|IU)$',
  caseSensitive: false,
);

/// 약품명 뒤의 숫자와 단위가 깨진 경우만 다시 읽는다.
List<({String original, Rect box})> findDoseRetryRegions(List<HocrLine> lines) {
  final regions = <({String original, Rect box})>[];
  for (final line in lines) {
    final text = StringBuffer();
    final spans = <({int start, int end, HocrWord word})>[];
    for (final (index, word) in line.words.indexed) {
      if (index > 0 && line.hasSpaceBefore(index)) text.write(' ');
      final start = text.length;
      text.write(word.text);
      spans.add((start: start, end: text.length, word: word));
    }
    final value = text.toString();
    for (final match in _suspectDose.allMatches(value)) {
      final original = match.group(1)!.trimRight();
      if (_validDose.hasMatch(original)) continue;
      final start = match.end - match.group(1)!.length;
      final end = start + original.length;
      Rect? box;
      for (final span in spans) {
        if (span.end <= start || span.start >= end) continue;
        final wordBox = span.word.box;
        final first = math.max(start, span.start) - span.start;
        final last = math.min(end, span.end) - span.start;
        // 한 단어 상자에 약품명과 숫자가 같이 있으면 글자 수로 경계를 추정한다.
        final unit = wordBox.width / (span.end - span.start);
        final part = Rect.fromLTRB(
          wordBox.left + unit * first,
          wordBox.top,
          wordBox.left + unit * last,
          wordBox.bottom,
        );
        box = box?.expandToInclude(part) ?? part;
      }
      if (box != null && !box.isEmpty) {
        regions.add((
          original: original,
          box: box.inflate(math.max(2, box.height * 0.10)),
        ));
      }
    }
  }
  return regions;
}

Future<List<DoseRetry>> retryOcrDoses(
  PreprocessedImage source,
  List<HocrLine> lines,
  Directory outDir,
) async {
  const maxRetries = 8;
  final regions = findDoseRetryRegions(lines).take(maxRetries).toList();
  if (regions.isEmpty) return const [];

  final codec = await instantiateImageCodec(
    await File(source.path).readAsBytes(),
  );
  final Image image;
  try {
    image = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }

  try {
    final results = <DoseRetry>[];
    final bounds = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    for (final region in regions) {
      final box = region.box;
      final widerBox = Rect.fromLTRB(
        box.left - box.height * 0.30,
        box.top,
        box.right + box.height * 0.45,
        box.bottom,
      );
      final candidates = <String>{};
      final crops = <DoseCrop>[];
      for (final (label, estimate, padding) in [
        ('기본 범위', box, 10),
        ('넓힌 범위', widerBox, 10),
        ('기본 범위 · 흰 여백 24px', box, 24),
      ]) {
        final clipped = estimate.intersect(bounds);
        if (clipped.isEmpty) continue;
        final crop = await _readDoseCrop(
          image,
          clipped,
          outDir,
          label,
          padding,
        );
        if (crop == null) continue;
        crops.add(crop);
        final text = crop.text;
        if (text != null && _validDose.hasMatch(text)) {
          candidates.add(text.replaceAll(RegExp(r'\s+'), ''));
        }
      }
      results.add((
        original: region.original,
        crops: crops,
        recognized: candidates.length == 1 ? candidates.single : null,
      ));
    }
    return results;
  } finally {
    image.dispose();
  }
}

Future<DoseCrop?> _readDoseCrop(
  Image image,
  Rect box,
  Directory outDir,
  String label,
  int padding,
) async {
  final crop = File(
    '${outDir.path}/dose_${DateTime.now().microsecondsSinceEpoch}.png',
  );
  Uint8List? input;
  try {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final width = box.width.ceil() + padding * 2;
    final height = box.height.ceil() + padding * 2;
    canvas.drawColor(const Color(0xffffffff), BlendMode.src);
    canvas.drawImageRect(
      image,
      box,
      Rect.fromLTWH(
        padding.toDouble(),
        padding.toDouble(),
        box.width,
        box.height,
      ),
      Paint(),
    );
    final picture = recorder.endRecording();
    try {
      final cropped = await picture.toImage(width, height);
      try {
        final png = await cropped.toByteData(format: ImageByteFormat.png);
        if (png == null) return null;
        input = png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
        await crop.writeAsBytes(input);
      } finally {
        cropped.dispose();
      }
    } finally {
      picture.dispose();
    }
    final ocr = await runOcr(
      crop.path,
      language: 'kor+eng',
      engine: OcrEngineChoice.tesseract,
      pageMode: OcrPageMode.line,
    );
    final candidate = parseHocr(ocr.hocr ?? '')
        .map((line) => line.text)
        .join(' ')
        .trim();
    return (label: label, png: input!, text: candidate);
  } on Exception {
    return input == null ? null : (label: label, png: input, text: null);
  } finally {
    if (await crop.exists()) await crop.delete();
  }
}
