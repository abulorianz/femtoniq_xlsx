import 'xlsx_protection.dart';

final RegExp _password = RegExp(r'^[\x20-\x7E]{1,15}$');

/// The `sheetProtection` element, or empty without [protection].
String protectionXml(XlsxProtection? protection) {
  if (protection == null) return '';
  final password = protection.password;
  var hash = '';
  if (password != null) {
    if (!_password.hasMatch(password)) {
      // The password itself stays out of the error.
      throw ArgumentError('not 1 to 15 printable ASCII characters', 'password');
    }
    hash = ' password="${passwordHash(password)}"';
  }
  return '<sheetProtection$hash sheet="1" objects="1" scenarios="1"/>';
}

/// The 16-bit password verifier of ECMA-376 Part 4, as four hex digits.
String passwordHash(String password) {
  var hash = 0;
  int rotate(int value) => ((value >> 14) & 1) | ((value << 1) & 0x7FFF);
  for (final unit in password.codeUnits.reversed) {
    hash = rotate(hash) ^ unit;
  }
  hash = rotate(hash) ^ password.length ^ 0xCE4B;
  return hash.toRadixString(16).padLeft(4, '0').toUpperCase();
}
