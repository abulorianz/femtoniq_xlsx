import 'xlsx_style.dart';

/// One cell of a sheet.
///
/// Text is stored as text, never as a formula, so a value that starts with
/// `=` cannot run anything when the file is opened.
sealed class XlsxCell {
  const XlsxCell({this.style});

  /// Replaces the style of the row when given.
  final XlsxStyle? style;
}

final class XlsxText extends XlsxCell {
  const XlsxText(this.value, {super.style});

  final String value;
}

/// A number given as its exact decimal text (`-1250`, `0.75`), so money
/// never passes through a floating point type here.
final class XlsxNumber extends XlsxCell {
  /// Throws [ArgumentError] when [value] is not plain decimal text.
  XlsxNumber(this.value, {super.style}) {
    if (!_plain.hasMatch(value)) {
      throw ArgumentError.value(value, 'value', 'not plain decimal text');
    }
  }

  static final RegExp _plain = RegExp(r'^-?(0|[1-9][0-9]*)(\.[0-9]+)?$');

  final String value;

  /// Excel keeps a number as a double, exact to 15 significant digits only,
  /// and shows at most 30 decimals. A number past either limit is written as
  /// text so no digit changes or disappears silently.
  bool get fitsExcel =>
      scale <= 30 &&
      value
              .replaceAll(RegExp(r'[-.]'), '')
              .replaceFirst(RegExp(r'^0+'), '')
              .length <=
          15;

  /// The digits after the point.
  int get scale {
    final point = value.indexOf('.');
    return point < 0 ? 0 : value.length - point - 1;
  }
}
