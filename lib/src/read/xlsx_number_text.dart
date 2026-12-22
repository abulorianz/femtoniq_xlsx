/// Numbers as Excel stores them, turned into plain decimal text.
library;

/// Excel shows a double to this many significant digits.
const int _significant = 15;

const int _zero = 0x30;
const int _nine = 0x39;
const int _plus = 0x2B;
const int _minus = 0x2D;
const int _point = 0x2E;

/// [raw], a number as stored in a cell such as `1.5E-3`, as plain decimal
/// text rounded to 15 significant digits, half away from zero, without
/// trailing zeros: `0.0015`. `null` when [raw] is not a number.
///
/// Read by hand, without regular expressions, since a sheet can hold
/// millions of numbers.
String? plainDecimal(String raw) {
  final text = raw.trim();
  final length = text.length;
  var at = 0;
  var negative = false;
  if (at < length) {
    final sign = text.codeUnitAt(at);
    if (sign == _plus || sign == _minus) {
      negative = sign == _minus;
      at++;
    }
  }
  final wholeStart = at;
  while (at < length && _isDigit(text.codeUnitAt(at))) {
    at++;
  }
  final wholeEnd = at;
  var fractionStart = at;
  var fractionEnd = at;
  if (at < length && text.codeUnitAt(at) == _point) {
    at++;
    fractionStart = at;
    while (at < length && _isDigit(text.codeUnitAt(at))) {
      at++;
    }
    fractionEnd = at;
  }
  if (wholeEnd == wholeStart && fractionEnd == fractionStart) return null;
  var exponent = 0;
  if (at < length) {
    final e = text.codeUnitAt(at);
    if (e != 0x45 && e != 0x65) return null; // E or e
    at++;
    var exponentNegative = false;
    if (at < length) {
      final sign = text.codeUnitAt(at);
      if (sign == _plus || sign == _minus) {
        exponentNegative = sign == _minus;
        at++;
      }
    }
    final digitsStart = at;
    while (at < length && _isDigit(text.codeUnitAt(at))) {
      exponent = exponent * 10 + text.codeUnitAt(at) - _zero;
      at++;
    }
    final count = at - digitsStart;
    if (count < 1 || count > 4) return null;
    if (exponentNegative) exponent = -exponent;
  }
  if (at != length) return null;

  // The number is 0.digits × 10^point.
  final units = <int>[
    for (var i = wholeStart; i < wholeEnd; i++) text.codeUnitAt(i),
    for (var i = fractionStart; i < fractionEnd; i++) text.codeUnitAt(i),
  ];
  var point = (wholeEnd - wholeStart) + exponent;
  var first = 0;
  while (first < units.length && units[first] == _zero) {
    first++;
  }
  point -= first;
  if (first == units.length) return '0';
  var digits = units.sublist(first);

  if (digits.length > _significant) {
    final roundUp = digits[_significant] >= 0x35; // '5'
    digits = digits.sublist(0, _significant);
    if (roundUp && _addOne(digits)) {
      // 999… became 1000…: one more digit before the point.
      point++;
      digits = <int>[0x31, ...digits.sublist(0, _significant - 1)];
    }
  }
  var last = digits.length;
  while (last > 0 && digits[last - 1] == _zero) {
    last--;
  }
  if (last == 0) return '0';
  final significant = String.fromCharCodes(digits, 0, last);

  final String plain;
  if (point <= 0) {
    plain = '0.${'0' * -point}$significant';
  } else if (point >= last) {
    plain = '$significant${'0' * (point - last)}';
  } else {
    plain =
        '${significant.substring(0, point)}.${significant.substring(point)}';
  }
  return negative ? '-$plain' : plain;
}

bool _isDigit(int unit) => unit >= _zero && unit <= _nine;

/// Adds one in the last place of [digits], in place. `true` when it
/// carried out of the first digit, leaving all zeros.
bool _addOne(List<int> digits) {
  for (var i = digits.length - 1; i >= 0; i--) {
    if (digits[i] == _nine) {
      digits[i] = _zero;
    } else {
      digits[i]++;
      return false;
    }
  }
  return true;
}
