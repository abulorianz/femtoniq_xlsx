/// How Excel shows a number. It changes what is seen, never the stored value.
final class XlsxFormat {
  /// Fixed [decimals] (0 to 30), with thousands separators unless
  /// [thousands] is `false`.
  const XlsxFormat.number({int decimals = 2, bool thousands = true})
    : this._(thousands ? '#,##0' : '0', decimals, '');

  /// The value times 100 with a `%` sign, so `0.15` shows as `15%`.
  const XlsxFormat.percent({int decimals = 0}) : this._('0', decimals, '%');

  /// An Excel format code, such as `#,##0 "IQD"`. It is written as given and
  /// its syntax is not checked.
  const XlsxFormat.custom(String code) : this._(code, null, '');

  const XlsxFormat._(this._base, this._decimals, this._suffix);

  /// No formatting.
  static const XlsxFormat general = XlsxFormat._('General', null, '');

  /// The value is stored as text, so every digit stays as written.
  static const XlsxFormat text = XlsxFormat._('@', null, '');

  final String _base;
  final int? _decimals;
  final String _suffix;

  /// The Excel format code. Throws [ArgumentError] for decimals outside
  /// 0 to 30, or a code that is empty or over 255 characters.
  String get code {
    final decimals = _decimals;
    if (decimals == null) {
      if (_base.isEmpty || _base.length > 255) {
        throw ArgumentError.value(_base, 'code', 'not 1 to 255 characters');
      }
      return _base;
    }
    if (decimals < 0 || decimals > 30) {
      throw ArgumentError.value(decimals, 'decimals', 'not from 0 to 30');
    }
    final fraction = decimals == 0 ? '' : '.${'0' * decimals}';
    return '$_base$fraction$_suffix';
  }

  @override
  bool operator ==(Object other) =>
      other is XlsxFormat &&
      other._base == _base &&
      other._decimals == _decimals &&
      other._suffix == _suffix;

  @override
  int get hashCode => Object.hash(_base, _decimals, _suffix);
}
