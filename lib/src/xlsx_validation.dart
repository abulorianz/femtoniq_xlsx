import 'xlsx_range.dart';

/// What the user may type in the cells of [range].
///
/// Excel checks it while typing; values already written are not checked.
sealed class XlsxValidation {
  const XlsxValidation(this.range);

  /// One of [values], picked from a drop-down list. No value holds a comma,
  /// and together with one comma between them they are 255 characters at most.
  const factory XlsxValidation.list(XlsxRange range, List<String> values) =
      XlsxListValidation;

  /// A number from [min] to [max], both included, given as plain decimal text.
  /// At least one of them is needed.
  const factory XlsxValidation.number(
    XlsxRange range, {
    String? min,
    String? max,
  }) = XlsxNumberValidation;

  /// A day from [from] to [to], both included. At least one of them is needed.
  const factory XlsxValidation.date(
    XlsxRange range, {
    DateTime? from,
    DateTime? to,
  }) = XlsxDateValidation;

  final XlsxRange range;
}

final class XlsxListValidation extends XlsxValidation {
  const XlsxListValidation(super.range, this.values);

  final List<String> values;
}

final class XlsxNumberValidation extends XlsxValidation {
  const XlsxNumberValidation(super.range, {this.min, this.max});

  final String? min;
  final String? max;
}

final class XlsxDateValidation extends XlsxValidation {
  const XlsxDateValidation(super.range, {this.from, this.to});

  final DateTime? from;
  final DateTime? to;
}
