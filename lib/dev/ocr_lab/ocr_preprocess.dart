// 개발용: OCR에 넣기 전에 사진을 손본다(회전 바로잡기, 크기, 흑백, 대비).
// 식별 API용 PhotoNormalizer(긴 변 2000, 5MB)와 목적이 달라 따로 둔다.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';

class OcrPreprocessOptions {
  const OcrPreprocessOptions({
    this.shortSide,
    this.grayscale = true,
    this.contrast = 1.5,
  });

  /// 짧은 변을 이 길이로 줄인다. null이면 원본 크기(키우지는 않는다).
  final int? shortSide;
  final bool grayscale;

  /// 1.0이면 그대로. 가운데 회색을 기준으로 밝은 곳은 더 밝게, 어두운 곳은 더 어둡게.
  final double contrast;

  bool get filters => grayscale || contrast != 1.0;
}

class PreprocessedImage {
  const PreprocessedImage({
    required this.path,
    required this.width,
    required this.height,
    required this.elapsed,
  });

  final String path;
  final int width;
  final int height;
  final Duration elapsed;
}

/// [sourcePath] 사진을 손봐서 임시 폴더에 PNG(필터 없으면 JPEG)로 쓴다.
/// EXIF 회전은 항상 바로잡는다. Tesseract는 EXIF를 보지 않아 누운 사진을 그대로 읽는다.
Future<PreprocessedImage> preprocessForOcr(
  String sourcePath,
  OcrPreprocessOptions options, {
  required Directory outDir,
}) async {
  final watch = Stopwatch()..start();
  final side = options.shortSide ?? 100000;
  final upright = await FlutterImageCompress.compressWithFile(
    sourcePath,
    minWidth: side,
    minHeight: side,
    quality: 95,
    autoCorrectionAngle: true,
    format: CompressFormat.jpeg,
  );
  if (upright == null) {
    throw const FileSystemException('사진을 읽지 못했어요');
  }

  final codec = await ui.instantiateImageCodec(upright);
  final source = (await codec.getNextFrame()).image;
  codec.dispose();
  final width = source.width;
  final height = source.height;
  final stamp = DateTime.now().microsecondsSinceEpoch;

  try {
    if (!options.filters) {
      final file = File('${outDir.path}/ocr_$stamp.jpg');
      await file.writeAsBytes(upright, flush: true);
      return PreprocessedImage(
        path: file.path,
        width: width,
        height: height,
        elapsed: watch.elapsed,
      );
    }

    final recorder = ui.PictureRecorder();
    final size = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    ui.Canvas(recorder).drawImageRect(
      source,
      size,
      size,
      ui.Paint()..colorFilter = ui.ColorFilter.matrix(colorMatrix(options)),
    );
    final picture = recorder.endRecording();
    final filtered = await picture.toImage(width, height);
    picture.dispose();
    try {
      final png = await filtered.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw const FileSystemException('사진을 바꾸지 못했어요');
      final file = File('${outDir.path}/ocr_$stamp.png');
      await file.writeAsBytes(png.buffer.asUint8List(), flush: true);
      return PreprocessedImage(
        path: file.path,
        width: width,
        height: height,
        elapsed: watch.elapsed,
      );
    } finally {
      filtered.dispose();
    }
  } finally {
    source.dispose();
  }
}

/// 흑백과 대비를 한 번에 거는 5x4 색 행렬(Flutter ColorFilter.matrix 순서).
List<double> colorMatrix(OcrPreprocessOptions options) {
  final c = options.contrast;
  // 대비: v' = c * v + (1 - c) * 128
  final offset = (1 - c) * 128;
  if (!options.grayscale) {
    return Float64List.fromList([
      c, 0, 0, 0, offset, //
      0, c, 0, 0, offset, //
      0, 0, c, 0, offset, //
      0, 0, 0, 1, 0, //
    ]);
  }
  // 흑백: ITU-R BT.601 밝기 가중치.
  const r = 0.299, g = 0.587, b = 0.114;
  final row = [c * r, c * g, c * b, 0.0, offset];
  return Float64List.fromList([...row, ...row, ...row, 0, 0, 0, 1, 0]);
}
