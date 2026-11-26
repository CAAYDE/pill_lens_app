import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/image/image_bytes.dart';
import 'package:pilllens/core/image/photo_normalizer.dart';

import 'jpeg_fixture.dart';

const _heicHead = [
  0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63, 0, 0, 0, 0, //
];

/// flutter_image_compress처럼 줄인다: 줄이기만 하고, 결과가 min 크기보다 작아지지 않게(짧은 변 기준).
({int width, int height}) _pluginScale(
  int width,
  int height,
  int minWidth,
  int minHeight,
) {
  final scale = math.max(1.0, math.min(width / minWidth, height / minHeight));
  return (width: (width / scale).floor(), height: (height / scale).floor());
}

class _FakeEncoder implements JpegEncoder {
  _FakeEncoder({
    this.sourceWidth = 4000,
    this.sourceHeight = 3000,
    int Function(int pixels, int quality)? bytesFor,
    this.fileResult,
  }) : _bytesFor = bytesFor ?? ((pixels, quality) => 1000);

  /// 회전을 적용한 뒤의 원본 크기.
  final int sourceWidth;
  final int sourceHeight;
  final int Function(int pixels, int quality) _bytesFor;

  /// 지정하면 fromFile이 이 값을 그대로 돌려준다(디코딩 실패, 이상한 결과 흉내).
  final Uint8List? Function()? fileResult;

  final calls = <String>[];

  Uint8List _encode(int w, int h, int minW, int minH, int quality) {
    final size = _pluginScale(w, h, minW, minH);
    return fakeJpeg(
      size.width,
      size.height,
      length: _bytesFor(size.width * size.height, quality),
    );
  }

  @override
  Future<Uint8List?> fromFile(
    String path, {
    required int minWidth,
    required int minHeight,
    required int quality,
  }) async {
    calls.add('file ${minWidth}x$minHeight q$quality');
    if (fileResult != null) return fileResult!();
    return _encode(sourceWidth, sourceHeight, minWidth, minHeight, quality);
  }

  @override
  Future<Uint8List?> fromJpeg(
    Uint8List jpeg, {
    required int minWidth,
    required int minHeight,
    required int quality,
  }) async {
    calls.add('jpeg ${minWidth}x$minHeight q$quality');
    final size = readJpegSize(jpeg)!;
    return _encode(size.width, size.height, minWidth, minHeight, quality);
  }

  @override
  Future<Uint8List?> cropCenterSquare(
    Uint8List jpeg, {
    required int quality,
  }) async {
    final size = readJpegSize(jpeg)!;
    final side = math.min(size.width, size.height);
    calls.add('crop ${side}x$side q$quality');
    return fakeJpeg(side, side, length: _bytesFor(side * side, quality));
  }
}

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('photo_normalizer'));
  tearDown(() => dir.deleteSync(recursive: true));

  String writeFile(List<int> bytes, [String name = 'photo.jpg']) {
    final file = File('${dir.path}/$name')..writeAsBytesSync(bytes);
    return file.path;
  }

  test('아이폰 HEIC 4000x3000은 JPEG 2000x1500이 된다', () async {
    final encoder = _FakeEncoder();
    final photo = await PhotoNormalizer(encoder: encoder)
        .normalize(writeFile(_heicHead, 'IMG_0001.jpg'));

    expect(isJpeg(photo.bytes), isTrue);
    expect((photo.width, photo.height), (2000, 1500));
    expect(photo.sourceKind, ImageKind.heif);
    expect(encoder.calls, ['file 2000x2000 q85', 'jpeg 2000x1500 q85']);
  });

  test('세로 사진도 긴 변을 2000에 맞춘다', () async {
    final photo = await PhotoNormalizer(
      encoder: _FakeEncoder(sourceWidth: 3024, sourceHeight: 4032),
    ).normalize(writeFile(fakeJpeg(4032, 3024)));

    expect((photo.width, photo.height), (1500, 2000));
  });

  test('이미 작은 JPEG도 한 번은 다시 인코딩해 회전 적용과 EXIF 삭제를 한다', () async {
    final encoder = _FakeEncoder(sourceWidth: 1600, sourceHeight: 1200);
    final photo = await PhotoNormalizer(encoder: encoder)
        .normalize(writeFile(fakeJpeg(1600, 1200)));

    expect((photo.width, photo.height), (1600, 1200));
    expect(encoder.calls, ['file 2000x2000 q85']);
  });

  test('어떤 원본 크기여도 긴 변이 2000을 넘지 않는다', () async {
    for (final (w, h) in [
      (4001, 2999),
      (3999, 3001),
      (6000, 4000),
      (2001, 2000),
      (9000, 1000),
    ]) {
      final photo = await PhotoNormalizer(
        encoder: _FakeEncoder(sourceWidth: w, sourceHeight: h),
      ).normalize(writeFile(_heicHead));
      expect(
        math.max(photo.width, photo.height),
        lessThanOrEqualTo(PhotoSpec.maxLongSide),
        reason: '${w}x$h',
      );
      expect(
        math.max(photo.width, photo.height),
        greaterThan(PhotoSpec.maxLongSide - 5),
        reason: '${w}x$h',
      );
    }
  });

  test('5MB를 넘으면 크기는 두고 품질을 낮춘다', () async {
    final encoder = _FakeEncoder(
      bytesFor: (pixels, quality) =>
          quality >= 70 ? PhotoSpec.maxBytes + 1 : PhotoSpec.maxBytes - 1,
    );
    final photo = await PhotoNormalizer(encoder: encoder)
        .normalize(writeFile(_heicHead));

    expect(photo.bytes.length, lessThanOrEqualTo(PhotoSpec.maxBytes));
    expect((photo.width, photo.height), (2000, 1500));
    expect(encoder.calls.last, 'jpeg 2000x1500 q55');
  });

  test('가장 낮은 품질로도 5MB를 넘으면 tooLarge', () async {
    final encoder = _FakeEncoder(
      bytesFor: (pixels, quality) => PhotoSpec.maxBytes + 1,
    );
    await expectLater(
      PhotoNormalizer(encoder: encoder).normalize(writeFile(_heicHead)),
      throwsA(_failure(PhotoNormalizeFailure.tooLarge)),
    );
  });

  test('모르는 형식은 디코딩을 시도하지 않고 unsupported', () async {
    final encoder = _FakeEncoder();
    await expectLater(
      PhotoNormalizer(encoder: encoder).normalize(writeFile([1, 2, 3, 4])),
      throwsA(_failure(PhotoNormalizeFailure.unsupported)),
    );
    expect(encoder.calls, isEmpty);
  });

  test('기기가 디코딩하지 못하면 unsupported', () async {
    await expectLater(
      PhotoNormalizer(encoder: _FakeEncoder(fileResult: () => null))
          .normalize(writeFile(_heicHead)),
      throwsA(_failure(PhotoNormalizeFailure.unsupported)),
    );
  });

  test('결과가 JPEG가 아니면 encodeFailed', () async {
    await expectLater(
      PhotoNormalizer(
        encoder: _FakeEncoder(
          fileResult: () => Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]),
        ),
      ).normalize(writeFile(_heicHead)),
      throwsA(_failure(PhotoNormalizeFailure.encodeFailed)),
    );
  });

  test('파일이 없거나 비어 있으면 unreadable', () async {
    const normalizer = PhotoNormalizer();
    await expectLater(
      normalizer.normalize('${dir.path}/none.jpg'),
      throwsA(_failure(PhotoNormalizeFailure.unreadable)),
    );
    await expectLater(
      normalizer.normalize(writeFile(const [])),
      throwsA(_failure(PhotoNormalizeFailure.unreadable)),
    );
  });

  test('촬영 화면 사진은 가운데 정사각형만 남기고 한 변을 2000에 맞춘다', () async {
    // 휴대폰 카메라 최대 해상도(세로 3000x4000).
    final encoder = _FakeEncoder(sourceWidth: 3000, sourceHeight: 4000);
    final photo = await PhotoNormalizer(encoder: encoder)
        .normalize(writeFile(fakeJpeg(4000, 3000)), cropToSquare: true);

    expect((photo.width, photo.height), (2000, 2000));
    expect(encoder.calls, ['file 2000x2000 q85', 'crop 2000x2000 q85']);
  });

  test('앨범 사진(자르기 끔)과 이미 정사각형인 사진은 자르지 않는다', () async {
    final album = _FakeEncoder(sourceWidth: 3000, sourceHeight: 4000);
    final photo = await PhotoNormalizer(encoder: album)
        .normalize(writeFile(fakeJpeg(4000, 3000)));
    expect((photo.width, photo.height), (1500, 2000));
    expect(album.calls.where((c) => c.startsWith('crop')), isEmpty);

    final square = _FakeEncoder(sourceWidth: 3000, sourceHeight: 3000);
    await PhotoNormalizer(encoder: square)
        .normalize(writeFile(fakeJpeg(3000, 3000)), cropToSquare: true);
    expect(square.calls.where((c) => c.startsWith('crop')), isEmpty);
  });

  test('자르기가 실패하면 encodeFailed', () async {
    await expectLater(
      PhotoNormalizer(encoder: _FailingCrop())
          .normalize(writeFile(_heicHead), cropToSquare: true),
      throwsA(_failure(PhotoNormalizeFailure.encodeFailed)),
    );
  });

  test('fitLongSide는 작은 사진을 그대로 둔다', () {
    expect(fitLongSide(1200, 900, 2000), (width: 1200, height: 900));
    expect(fitLongSide(4000, 3000, 2000), (width: 2000, height: 1500));
  });
}

Matcher _failure(PhotoNormalizeFailure failure) =>
    isA<PhotoNormalizeException>().having(
      (error) => error.failure,
      'failure',
      failure,
    );

class _FailingCrop extends _FakeEncoder {
  @override
  Future<Uint8List?> cropCenterSquare(
    Uint8List jpeg, {
    required int quality,
  }) async => null;
}
