// 개발용: OCR에 넣기 전에 사진을 손본다(회전 바로잡기, 크기, 흑백, 대비).
// 식별 API용 PhotoNormalizer(긴 변 2000, 5MB)와 목적이 달라 따로 둔다.
//
// 픽셀 작업은 GPU(Canvas, Picture.toImage)를 쓰지 않고 백그라운드 isolate에서 한다.
// GPU로 큰 사진을 그리고 PNG로 만들면 그리기 스레드가 몇 초씩 막혀서, M20에서 앨범에서
// 돌아온 직후 화면 전체가 하얗게 남았다(11/25).
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';

class OcrPreprocessOptions {
  const OcrPreprocessOptions({
    required this.shortSide,
    this.grayscale = true,
    this.contrast = 1.5,
    this.adaptiveThreshold = false,
  });

  /// 짧은 변을 이 길이로 줄인다(키우지는 않는다).
  final int shortSide;
  final bool grayscale;

  /// 1.0이면 그대로. 가운데 회색(128)을 기준으로 밝은 곳은 더 밝게, 어두운 곳은 더 어둡게.
  final double contrast;

  final bool adaptiveThreshold;

  bool get filters => adaptiveThreshold || grayscale || contrast != 1.0;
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

/// Reads dimensions for the lab summary while passing the original file to ML Kit.
Future<PreprocessedImage> originalImageForOcr(String path) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(path);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      return PreprocessedImage(
        path: path,
        width: descriptor.width,
        height: descriptor.height,
        elapsed: Duration.zero,
      );
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

/// [sourcePath] 사진을 손봐서 [outDir]에 쓴다. 필터가 있으면 BMP, 없으면 JPEG.
/// EXIF 회전은 항상 바로잡는다. Tesseract는 EXIF를 보지 않아 누운 사진을 그대로 읽는다.
Future<PreprocessedImage> preprocessForOcr(
  String sourcePath,
  OcrPreprocessOptions options, {
  required Directory outDir,
}) async {
  final watch = Stopwatch()..start();
  // 줄이기와 회전은 플러그인이 네이티브 스레드에서 한다.
  final upright = await FlutterImageCompress.compressWithFile(
    sourcePath,
    minWidth: options.shortSide,
    minHeight: options.shortSide,
    quality: 95,
    autoCorrectionAngle: true,
    format: CompressFormat.jpeg,
  );
  if (upright == null) {
    throw const FileSystemException('사진을 읽지 못했어요');
  }
  final stamp = DateTime.now().microsecondsSinceEpoch;

  final buffer = await ui.ImmutableBuffer.fromUint8List(upright);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  final width = descriptor.width;
  final height = descriptor.height;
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

    final codec = await descriptor.instantiateCodec();
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final ByteData? rgba;
    try {
      rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    } finally {
      image.dispose();
    }
    if (rgba == null) throw const FileSystemException('사진을 바꾸지 못했어요');

    final pixels = rgba.buffer.asUint8List(
      rgba.offsetInBytes,
      rgba.lengthInBytes,
    );
    final grayscale = options.grayscale;
    final contrast = options.contrast;
    final adaptiveThreshold = options.adaptiveThreshold;
    final bmp = await Isolate.run(
      () => encodeAdjustedBmp(
        pixels,
        width,
        height,
        grayscale: grayscale,
        contrast: contrast,
        adaptiveThreshold: adaptiveThreshold,
      ),
    );
    final file = File('${outDir.path}/ocr_$stamp.bmp');
    await file.writeAsBytes(bmp, flush: true);
    return PreprocessedImage(
      path: file.path,
      width: width,
      height: height,
      elapsed: watch.elapsed,
    );
  } finally {
    descriptor.dispose();
    buffer.dispose();
  }
}

/// 한 채널 값에 대비를 건다: v' = c(v - 128) + 128, 0~255로 자른다.
int adjustContrast(double value, double contrast) {
  final v = (contrast * (value - 128) + 128).round();
  return v < 0 ? 0 : (v > 255 ? 255 : v);
}

/// RGBA 픽셀을 흑백, 대비를 적용한 BMP로 만든다.
/// 흑백이면 8비트 회색 팔레트, 아니면 24비트. Android BitmapFactory와 iOS UIImage 모두 읽는다.
Uint8List encodeAdjustedBmp(
  Uint8List rgba,
  int width,
  int height, {
  required bool grayscale,
  required double contrast,
  bool adaptiveThreshold = false,
}) {
  final useGrayscale = grayscale || adaptiveThreshold;
  final bytesPerPixel = useGrayscale ? 1 : 3;
  final rowSize = (width * bytesPerPixel + 3) & ~3; // 행은 4바이트 단위로 채운다.
  final paletteSize = useGrayscale ? 256 * 4 : 0;
  final dataOffset = 14 + 40 + paletteSize;
  final fileSize = dataOffset + rowSize * height;
  final out = Uint8List(fileSize);
  final header = ByteData.sublistView(out);

  // BITMAPFILEHEADER
  out[0] = 0x42; // B
  out[1] = 0x4D; // M
  header.setUint32(2, fileSize, Endian.little);
  header.setUint32(10, dataOffset, Endian.little);
  // BITMAPINFOHEADER
  header.setUint32(14, 40, Endian.little);
  header.setInt32(18, width, Endian.little);
  header.setInt32(22, height, Endian.little); // 양수: 아래 행부터 저장
  header.setUint16(26, 1, Endian.little);
  header.setUint16(28, bytesPerPixel * 8, Endian.little);
  header.setUint32(34, rowSize * height, Endian.little);
  header.setInt32(38, 2835, Endian.little); // 72dpi
  header.setInt32(42, 2835, Endian.little);
  if (useGrayscale) {
    header.setUint32(46, 256, Endian.little);
    for (var i = 0; i < 256; i++) {
      final p = 54 + i * 4;
      out[p] = i;
      out[p + 1] = i;
      out[p + 2] = i;
    }
  }

  if (adaptiveThreshold) {
    _writeAdaptiveThreshold(rgba, width, height, out, dataOffset, rowSize);
    return out;
  }

  // 대비 표를 미리 만들어 픽셀마다 곱셈을 하지 않는다.
  final table = Uint8List(256);
  for (var v = 0; v < 256; v++) {
    table[v] = adjustContrast(v.toDouble(), contrast);
  }

  for (var y = 0; y < height; y++) {
    var src = y * width * 4;
    var dst = dataOffset + (height - 1 - y) * rowSize;
    for (var x = 0; x < width; x++, src += 4) {
      final r = rgba[src], g = rgba[src + 1], b = rgba[src + 2];
      if (grayscale) {
        // ITU-R BT.601 밝기, 정수로: (77R + 150G + 29B) / 256
        out[dst++] = table[(77 * r + 150 * g + 29 * b) >> 8];
      } else {
        out[dst++] = table[b];
        out[dst++] = table[g];
        out[dst++] = table[r];
      }
    }
  }
  return out;
}

/// 가까운 영역의 평균 밝기보다 충분히 어두운 픽셀을 글자로 남긴다.
void _writeAdaptiveThreshold(
  Uint8List rgba,
  int width,
  int height,
  Uint8List out,
  int dataOffset,
  int rowSize,
) {
  final luminance = Uint8List(width * height);
  for (var i = 0, src = 0; i < luminance.length; i++, src += 4) {
    luminance[i] =
        (77 * rgba[src] + 150 * rgba[src + 1] + 29 * rgba[src + 2]) >> 8;
  }

  final radius = (math.min(width, height) / 80).round().clamp(8, 48);
  const minimumDifference = 12;
  final columnSums = Uint32List(width);
  var top = 0;
  var bottom = 0;
  for (var y = 0; y < height; y++) {
    while (bottom < math.min(height, y + radius + 1)) {
      final row = bottom++ * width;
      for (var x = 0; x < width; x++) {
        columnSums[x] += luminance[row + x];
      }
    }
    if (top < y - radius) {
      final row = top++ * width;
      for (var x = 0; x < width; x++) {
        columnSums[x] -= luminance[row + x];
      }
    }

    var left = 0;
    var right = 0;
    var sum = 0;
    final src = y * width;
    final dst = dataOffset + (height - 1 - y) * rowSize;
    for (var x = 0; x < width; x++) {
      while (right < math.min(width, x + radius + 1)) {
        sum += columnSums[right++];
      }
      if (left < x - radius) sum -= columnSums[left++];
      final count = (bottom - top) * (right - left);
      out[dst + x] = (luminance[src + x] + minimumDifference) * count < sum
          ? 0
          : 255;
    }
  }
}
