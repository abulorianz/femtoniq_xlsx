import 'xlsx_limits.dart';
import 'xlsx_reference.dart';

/// A rectangle of cells written as in Excel, such as `A1:C1`.
///
/// It is checked when the workbook is built.
final class XlsxRange {
  const XlsxRange(this.reference);

  /// The first and last cell, the first one not below or after the last.
  final String reference;
}

/// The cells of a range, counted from 0.
typedef CellArea = ({
  int firstRow,
  int firstColumn,
  int lastRow,
  int lastColumn,
});

final RegExp _range = RegExp(
  r'^([A-Z]{1,3})([1-9][0-9]{0,6}):([A-Z]{1,3})([1-9][0-9]{0,6})$',
);

/// Throws [ArgumentError] when [range] is not a range inside a sheet.
CellArea areaOf(XlsxRange range) {
  final match = _range.firstMatch(range.reference);
  if (match != null) {
    final area = (
      firstRow: int.parse(match.group(2)!) - 1,
      firstColumn: _columnIndex(match.group(1)!),
      lastRow: int.parse(match.group(4)!) - 1,
      lastColumn: _columnIndex(match.group(3)!),
    );
    if (area.firstRow <= area.lastRow &&
        area.firstColumn <= area.lastColumn &&
        area.lastRow < maxRows &&
        area.lastColumn < maxColumns) {
      return area;
    }
  }
  throw ArgumentError.value(range.reference, 'reference', 'not a range');
}

/// The `A1:C3` text of [area].
String referenceOf(CellArea area) =>
    '${columnName(area.firstColumn)}${area.firstRow + 1}:'
    '${columnName(area.lastColumn)}${area.lastRow + 1}';

int _columnIndex(String name) =>
    name.codeUnits.fold(0, (index, unit) => index * 26 + unit - 0x40) - 1;
