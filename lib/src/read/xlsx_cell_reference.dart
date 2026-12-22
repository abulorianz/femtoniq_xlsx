/// Cell references as they stand in a sheet.
library;

/// The column and row, counted from 0, of a cell reference such as `B12`:
/// one to three capital letters, then one to seven digits. `null` for
/// anything else. Read by hand, since every cell has one. Row 0 (`A0`) is
/// given as -1 and left to the caller.
(int, int)? readCellReference(String reference) {
  final length = reference.length;
  var at = 0;
  var column = 0;
  while (at < length && at < 4) {
    final unit = reference.codeUnitAt(at);
    if (unit < 0x41 || unit > 0x5A) break; // A to Z
    column = column * 26 + unit - 0x40;
    at++;
  }
  if (at == 0 || at > 3) return null;
  final digits = length - at;
  if (digits < 1 || digits > 7) return null;
  var row = 0;
  for (; at < length; at++) {
    final unit = reference.codeUnitAt(at);
    if (unit < 0x30 || unit > 0x39) return null;
    row = row * 10 + unit - 0x30;
  }
  return (column - 1, row - 1);
}
