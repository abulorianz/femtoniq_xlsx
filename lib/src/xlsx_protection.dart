/// Stops editing a sheet. Cells styled with `locked: false` stay editable.
///
/// This is not security: the file is not encrypted, the password is kept as a
/// weak 16-bit hash, and anyone can remove it. It only guards against changes
/// made by mistake.
final class XlsxProtection {
  const XlsxProtection({this.password});

  /// 1 to 15 printable ASCII characters; `null` asks for none.
  final String? password;
}
