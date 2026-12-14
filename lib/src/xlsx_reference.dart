/// `A` … `Z`, `AA` … for a column counted from 0.
String columnName(int index) {
  var name = '';
  for (var n = index; n >= 0; n = n ~/ 26 - 1) {
    name = '${String.fromCharCode(0x41 + n % 26)}$name';
  }
  return name;
}
