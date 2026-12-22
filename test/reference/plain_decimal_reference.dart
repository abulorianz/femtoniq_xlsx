/// The number reading of 1.1.0, kept unchanged as the reference that the
/// faster reader is checked against.
library;

final RegExp _number = RegExp(
  r'^([+-])?([0-9]*)(?:\.([0-9]*))?(?:[eE]([+-]?[0-9]{1,4}))?$',
);

/// Excel shows a double to this many significant digits.
const int _significant = 15;

/// [raw], a number as stored in a cell such as `1.5E-3`, as plain decimal
/// text rounded to 15 significant digits, half away from zero, without
/// trailing zeros: `0.0015`. `null` when [raw] is not a number.
String? referencePlainDecimal(String raw) {
  final match = _number.firstMatch(raw.trim());
  if (match == null) return null;
  final whole = match.group(2) ?? '';
  final fraction = match.group(3) ?? '';
  if (whole.isEmpty && fraction.isEmpty) return null;
  final negative = match.group(1) == '-';
  final exponent = int.parse(match.group(4) ?? '0');

  // The number is 0.digits × 10^point.
  var digits = '$whole$fraction';
  var point = whole.length + exponent;
  final leading = digits.length - digits.replaceFirst(RegExp('^0+'), '').length;
  digits = digits.substring(leading);
  point -= leading;
  if (digits.isEmpty) return '0';

  if (digits.length > _significant) {
    final roundUp = digits.codeUnitAt(_significant) >= 0x35; // '5'
    digits = digits.substring(0, _significant);
    if (roundUp) {
      final carried = _addOne(digits);
      if (carried.length > digits.length) point++;
      digits = carried.substring(0, _significant);
    }
  }
  digits = digits.replaceFirst(RegExp(r'0+$'), '');
  if (digits.isEmpty) return '0';

  final String text;
  if (point <= 0) {
    text = '0.${'0' * -point}$digits';
  } else if (point >= digits.length) {
    text = '$digits${'0' * (point - digits.length)}';
  } else {
    text = '${digits.substring(0, point)}.${digits.substring(point)}';
  }
  return negative ? '-$text' : text;
}

/// [digits] plus one in the last place, one digit longer on a carry.
String _addOne(String digits) {
  final units = digits.codeUnits.toList();
  for (var i = units.length - 1; i >= 0; i--) {
    if (units[i] == 0x39) {
      units[i] = 0x30;
    } else {
      units[i]++;
      return String.fromCharCodes(units);
    }
  }
  return '1${String.fromCharCodes(units)}';
}
