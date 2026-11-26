import 'dart:typed_data';

/// 파일 앞 바이트로 판별한 이미지 형식. 확장자는 믿지 않는다(아이폰 HEIC가 .jpg로 오기도 함).
enum ImageKind { jpeg, png, heif, webp, gif, bmp, unknown }

/// 형식을 판별하는 데 필요한 앞 바이트 수.
const imageHeadLength = 16;

ImageKind sniffImageKind(Uint8List head) {
  bool startsWith(List<int> sig, [int offset = 0]) {
    if (head.length < offset + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (head[offset + i] != sig[i]) return false;
    }
    return true;
  }

  if (startsWith(const [0xFF, 0xD8, 0xFF])) return ImageKind.jpeg;
  if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return ImageKind.png;
  }
  if (startsWith('GIF8'.codeUnits)) return ImageKind.gif;
  if (startsWith('RIFF'.codeUnits) && startsWith('WEBP'.codeUnits, 8)) {
    return ImageKind.webp;
  }
  if (startsWith('BM'.codeUnits)) return ImageKind.bmp;
  // HEIF 계열(HEIC, AVIF 포함)은 4번째 바이트부터 「ftyp」 상자가 오고 그 뒤에 브랜드가 온다.
  if (startsWith('ftyp'.codeUnits, 4) && head.length >= 12) {
    final brand = String.fromCharCodes(head.sublist(8, 12));
    if (_heifBrands.contains(brand)) return ImageKind.heif;
  }
  return ImageKind.unknown;
}

const _heifBrands = {
  'heic', 'heix', 'hevc', 'hevx', 'heim', 'heis', 'mif1', 'msf1', 'avif', //
};

bool isJpeg(Uint8List bytes) => sniffImageKind(bytes) == ImageKind.jpeg;

/// JPEG의 SOF 마커에서 픽셀 크기를 읽는다. 전체를 디코딩하지 않는다.
/// EXIF 회전은 반영하지 않은 값이다(변환한 JPEG는 회전을 픽셀에 적용하고 EXIF를 지워서 그대로 맞음).
({int width, int height})? readJpegSize(Uint8List bytes) {
  if (!isJpeg(bytes)) return null;
  var i = 2;
  while (i + 3 < bytes.length) {
    if (bytes[i] != 0xFF) return null;
    final marker = bytes[i + 1];
    // 채움 바이트
    if (marker == 0xFF) {
      i++;
      continue;
    }
    // 길이가 없는 마커
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      i += 2;
      continue;
    }
    // 이미지 데이터가 시작됐는데 SOF가 없었음
    if (marker == 0xD9 || marker == 0xDA) return null;
    final length = (bytes[i + 2] << 8) | bytes[i + 3];
    if (length < 2) return null;
    final isSof =
        marker >= 0xC0 &&
        marker <= 0xCF &&
        marker != 0xC4 &&
        marker != 0xC8 &&
        marker != 0xCC;
    if (isSof) {
      if (i + 8 >= bytes.length) return null;
      final height = (bytes[i + 5] << 8) | bytes[i + 6];
      final width = (bytes[i + 7] << 8) | bytes[i + 8];
      if (width == 0 || height == 0) return null;
      return (width: width, height: height);
    }
    i += 2 + length;
  }
  return null;
}
