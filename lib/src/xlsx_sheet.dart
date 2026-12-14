import 'xlsx_cell.dart';

/// One sheet of a workbook.
final class XlsxSheet {
  const XlsxSheet({
    required this.name,
    required this.rows,
    this.boldRows = const <int>{},
    this.columnWidths = const <int>[],
    this.rightToLeft = false,
  });

  /// 1 to 31 characters, none of `[]:*?/\`, unique in the workbook. It cannot
  /// start or end with `'`, and `History` is reserved by Excel.
  final String name;

  /// The cells from the first row down; `null` leaves a cell empty.
  final List<List<XlsxCell?>> rows;

  /// The indexes in [rows] written in bold (titles, headers, totals).
  final Set<int> boldRows;

  /// Widths in characters (0 to 255), from the first column.
  final List<int> columnWidths;

  /// Column A on the right, for right-to-left languages such as Arabic.
  final bool rightToLeft;
}
