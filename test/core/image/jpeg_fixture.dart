import 'dart:typed_data';

/// SOF 마커까지 들어 있는 가짜 JPEG. [length]를 주면 뒤를 0으로 채워 그 길이로 맞춘다.
Uint8List fakeJpeg(
  int width,
  int height, {
  int? length,
  bool progressive = false,
}) {
  final header = <int>[
    0xFF, 0xD8, // SOI
    0xFF, 0xE0, 0x00, 0x06, 0x4A, 0x46, 0x49, 0x46, // APP0 (JFIF)
    0xFF, progressive ? 0xC2 : 0xC0, 0x00, 0x0B, 0x08, //
    height >> 8, height & 0xFF, width >> 8, width & 0xFF,
    0x01, 0x01, 0x11, 0x00,
    0xFF, 0xDA, 0x00, 0x02, // SOS
  ];
  final bytes = Uint8List(
    length == null || length < header.length + 2 ? header.length + 2 : length,
  );
  bytes.setAll(0, header);
  bytes[bytes.length - 2] = 0xFF;
  bytes[bytes.length - 1] = 0xD9; // EOI
  return bytes;
}
