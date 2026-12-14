import 'dart:typed_data' show Uint8List;

/// A PNG or JPEG picture whose top left corner sits on [cell], such as `E2`.
final class XlsxImage {
  const XlsxImage({
    required this.cell,
    required this.bytes,
    required this.width,
    required this.height,
  });

  final String cell;

  /// The whole picture file.
  final Uint8List bytes;

  /// The size it is shown at, in pixels, 1 to 10000.
  final int width;
  final int height;
}
