import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';

import 'image_bytes.dart';

/// 알약 식별 API(`POST /api/pills/identify`, 백엔드 #89)가 받는 사진 규격.
/// JPEG만 받고 서버는 변환하지 않는다. 긴 변 약 2000px, 5MB 이하.
abstract final class PhotoSpec {
  static const maxLongSide = 2000;
  static const maxBytes = 5 * 1024 * 1024;
  static const quality = 85;

  /// 5MB를 넘을 때 차례로 낮춰 보는 품질.
  static const fallbackQualities = [70, 55, 40];
}

/// 보낼 준비가 된 사진. [bytes]는 항상 JPEG이고 회전이 픽셀에 적용돼 EXIF가 없다.
/// 그래서 식별 응답의 `box`를 이 크기 기준으로 화면 사진 위에 그대로 그리면 된다.
class NormalizedPhoto {
  const NormalizedPhoto({
    required this.bytes,
    required this.width,
    required this.height,
    required this.sourceKind,
  });

  final Uint8List bytes;
  final int width;
  final int height;

  /// 원본 형식(로그, 디버깅용).
  final ImageKind sourceKind;
}

enum PhotoNormalizeFailure {
  /// 파일이 없거나 비어 있음.
  unreadable,

  /// 판별할 수 없는 형식이거나 기기가 디코딩하지 못함(예: Android 9 미만의 HEIC).
  unsupported,

  /// 가장 낮은 품질로도 5MB를 넘음.
  tooLarge,

  /// 변환 결과가 JPEG가 아니거나 크기를 읽을 수 없음(라이브러리 문제).
  encodeFailed,
}

class PhotoNormalizeException implements Exception {
  const PhotoNormalizeException(this.failure, [this.detail]);

  final PhotoNormalizeFailure failure;
  final String? detail;

  @override
  String toString() =>
      'PhotoNormalizeException(${failure.name}${detail == null ? '' : ', $detail'})';
}

/// 실제 디코딩, 인코딩을 맡는 쪽. 테스트에서는 가짜로 바꾼다.
///
/// 크기 인자는 flutter_image_compress 방식이다: 줄이기만 하고 키우지 않으며,
/// 결과가 [minWidth] x [minHeight]보다 작아지지 않는 가장 작은 크기로 줄인다(짧은 변 기준).
abstract interface class JpegEncoder {
  /// 아무 형식의 파일을 JPEG로. EXIF 회전을 픽셀에 적용하고 EXIF는 지운다.
  /// 디코딩하지 못하면 null.
  Future<Uint8List?> fromFile(
    String path, {
    required int minWidth,
    required int minHeight,
    required int quality,
  });

  /// 이미 회전이 적용된 JPEG를 다시 줄이거나 품질을 낮춘다.
  Future<Uint8List?> fromJpeg(
    Uint8List jpeg, {
    required int minWidth,
    required int minHeight,
    required int quality,
  });

  /// 회전이 적용된 JPEG의 가운데 정사각형(한 변 = 짧은 변)만 남긴다. 실패하면 null.
  Future<Uint8List?> cropCenterSquare(Uint8List jpeg, {required int quality});
}

class PluginJpegEncoder implements JpegEncoder {
  const PluginJpegEncoder();

  @override
  Future<Uint8List?> fromFile(
    String path, {
    required int minWidth,
    required int minHeight,
    required int quality,
  }) async {
    try {
      return await FlutterImageCompress.compressWithFile(
        path,
        minWidth: minWidth,
        minHeight: minHeight,
        quality: quality,
        format: CompressFormat.jpeg,
        autoCorrectionAngle: true,
        // EXIF에는 촬영 위치(GPS)가 들어 있을 수 있어 보내지 않는다.
        keepExif: false,
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<Uint8List?> fromJpeg(
    Uint8List jpeg, {
    required int minWidth,
    required int minHeight,
    required int quality,
  }) async {
    try {
      return await FlutterImageCompress.compressWithList(
        jpeg,
        minWidth: minWidth,
        minHeight: minHeight,
        quality: quality,
        format: CompressFormat.jpeg,
        autoCorrectionAngle: false,
        keepExif: false,
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<Uint8List?> cropCenterSquare(
    Uint8List jpeg, {
    required int quality,
  }) async {
    ui.Image? source;
    ui.Image? cropped;
    try {
      final codec = await ui.instantiateImageCodec(jpeg);
      source = (await codec.getNextFrame()).image;
      codec.dispose();
      final side = math.min(source.width, source.height);
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(
        source,
        ui.Rect.fromLTWH(
          ((source.width - side) / 2).floorToDouble(),
          ((source.height - side) / 2).floorToDouble(),
          side.toDouble(),
          side.toDouble(),
        ),
        ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.none,
      );
      final picture = recorder.endRecording();
      cropped = await picture.toImage(side, side);
      picture.dispose();
      // 플러그인은 인코딩된 이미지만 받아서 PNG를 거쳐 다시 JPEG로 만든다.
      final png = await cropped.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) return null;
      return await FlutterImageCompress.compressWithList(
        png.buffer.asUint8List(),
        minWidth: side,
        minHeight: side,
        quality: quality,
        format: CompressFormat.jpeg,
        autoCorrectionAngle: false,
        keepExif: false,
      );
    } on Object {
      return null;
    } finally {
      source?.dispose();
      cropped?.dispose();
    }
  }
}

/// 찍거나 고른 사진을 식별 API 규격(JPEG, 긴 변 2000px 이하, 5MB 이하)으로 맞춘다.
///
/// 원본이 이미 JPEG여도 항상 다시 인코딩한다. 회전을 픽셀에 적용하고 EXIF(위치 정보 포함)를
/// 지우기 위해서다.
class PhotoNormalizer {
  const PhotoNormalizer({this.encoder = const PluginJpegEncoder()});

  final JpegEncoder encoder;

  /// [cropToSquare]는 1-1 촬영 화면에서 찍은 사진일 때 켠다. 화면의 네모 안에 보이던 것은
  /// 찍힌 사진의 가운데 정사각형이라, 그 바깥(옆 칸 알약 등)은 보내지 않는다.
  Future<NormalizedPhoto> normalize(
    String path, {
    bool cropToSquare = false,
  }) async {
    final kind = sniffImageKind(await _readHead(path));
    if (kind == ImageKind.unknown) {
      throw const PhotoNormalizeException(PhotoNormalizeFailure.unsupported);
    }

    // 1차: JPEG로 바꾸고 회전 적용. 짧은 변 기준이라 긴 변은 아직 2000을 넘을 수 있다.
    const side = PhotoSpec.maxLongSide;
    var bytes =
        await encoder.fromFile(
          path,
          minWidth: side,
          minHeight: side,
          quality: PhotoSpec.quality,
        ) ??
        (throw PhotoNormalizeException(
          PhotoNormalizeFailure.unsupported,
          kind.name,
        ));
    var size = _sizeOf(bytes);

    // 네모 밖 자르기. 1차가 짧은 변을 2000 근처로 맞춰 두어 잘라도 2000 가까이 남는다.
    if (cropToSquare && size.width != size.height) {
      bytes = _require(
        await encoder.cropCenterSquare(bytes, quality: PhotoSpec.quality),
      );
      size = _sizeOf(bytes);
    }

    // 2차: 긴 변을 2000에 맞춤.
    if (math.max(size.width, size.height) > side) {
      final target = fitLongSide(size.width, size.height, side);
      bytes = _require(
        await encoder.fromJpeg(
          bytes,
          minWidth: target.width,
          minHeight: target.height,
          quality: PhotoSpec.quality,
        ),
      );
      size = _sizeOf(bytes);
    }

    // 그래도 5MB를 넘으면 크기는 두고 품질만 낮춘다.
    for (final quality in PhotoSpec.fallbackQualities) {
      if (bytes.length <= PhotoSpec.maxBytes) break;
      bytes = _require(
        await encoder.fromJpeg(
          bytes,
          minWidth: size.width,
          minHeight: size.height,
          quality: quality,
        ),
      );
      size = _sizeOf(bytes);
    }
    if (bytes.length > PhotoSpec.maxBytes) {
      throw PhotoNormalizeException(
        PhotoNormalizeFailure.tooLarge,
        '${bytes.length} bytes',
      );
    }

    return NormalizedPhoto(
      bytes: bytes,
      width: size.width,
      height: size.height,
      sourceKind: kind,
    );
  }

  Future<Uint8List> _readHead(String path) async {
    RandomAccessFile? file;
    try {
      file = await File(path).open();
      final head = await file.read(imageHeadLength);
      if (head.isEmpty) {
        throw const PhotoNormalizeException(PhotoNormalizeFailure.unreadable);
      }
      return head;
    } on FileSystemException catch (error) {
      throw PhotoNormalizeException(
        PhotoNormalizeFailure.unreadable,
        error.message,
      );
    } finally {
      await file?.close();
    }
  }

  Uint8List _require(Uint8List? bytes) =>
      bytes ??
      (throw const PhotoNormalizeException(PhotoNormalizeFailure.encodeFailed));

  ({int width, int height}) _sizeOf(Uint8List bytes) =>
      readJpegSize(bytes) ??
      (throw const PhotoNormalizeException(
        PhotoNormalizeFailure.encodeFailed,
        'not a jpeg',
      ));
}

/// 긴 변이 [maxSide] 이하가 되게 줄일 때 JpegEncoder에 넘길 크기.
/// 내림으로 구해서, 짧은 변 기준으로 줄이는 라이브러리가 [maxSide]를 넘기지 않게 한다.
({int width, int height}) fitLongSide(int width, int height, int maxSide) {
  final longSide = math.max(width, height);
  if (longSide <= maxSide) return (width: width, height: height);
  final ratio = maxSide / longSide;
  return (
    width: math.max(1, (width * ratio).floor()),
    height: math.max(1, (height * ratio).floor()),
  );
}
