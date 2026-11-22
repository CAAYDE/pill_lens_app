import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/image/image_bytes.dart';

import 'jpeg_fixture.dart';

Uint8List _bytes(List<int> values) => Uint8List.fromList(values);

Uint8List _ftyp(String brand) => _bytes([
  0, 0, 0, 0x18, //
  ...'ftyp'.codeUnits,
  ...brand.codeUnits,
  0, 0, 0, 0,
]);

void main() {
  group('sniffImageKind', () {
    test('앞 바이트로 형식을 가린다', () {
      expect(sniffImageKind(fakeJpeg(10, 10)), ImageKind.jpeg);
      expect(
        sniffImageKind(
          _bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0]),
        ),
        ImageKind.png,
      );
      expect(sniffImageKind(_bytes('GIF89a'.codeUnits)), ImageKind.gif);
      expect(
        sniffImageKind(
          _bytes([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits]),
        ),
        ImageKind.webp,
      );
      expect(sniffImageKind(_bytes('BM....'.codeUnits)), ImageKind.bmp);
    });

    test('아이폰 HEIC와 HEIF 계열 브랜드', () {
      for (final brand in ['heic', 'heix', 'mif1', 'avif']) {
        expect(sniffImageKind(_ftyp(brand)), ImageKind.heif, reason: brand);
      }
    });

    test('동영상(ftyp mp42)이나 모르는 형식은 unknown', () {
      expect(sniffImageKind(_ftyp('mp42')), ImageKind.unknown);
      expect(sniffImageKind(_bytes([1, 2, 3])), ImageKind.unknown);
      expect(sniffImageKind(Uint8List(0)), ImageKind.unknown);
    });
  });

  group('readJpegSize', () {
    test('앞에 APP 구간이 있어도 SOF에서 크기를 읽는다', () {
      expect(readJpegSize(fakeJpeg(2000, 1500)), (width: 2000, height: 1500));
      expect(readJpegSize(fakeJpeg(1500, 2000, progressive: true)), (
        width: 1500,
        height: 2000,
      ));
    });

    test('SOF 없이 이미지 데이터가 시작되거나 잘린 파일이면 null', () {
      expect(readJpegSize(_bytes([0xFF, 0xD8, 0xFF, 0xDA, 0, 2])), isNull);
      expect(readJpegSize(fakeJpeg(10, 10).sublist(0, 8)), isNull);
      expect(readJpegSize(_bytes([0x89, 0x50])), isNull);
    });
  });
}
