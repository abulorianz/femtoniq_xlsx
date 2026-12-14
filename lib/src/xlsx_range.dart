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

/// Whether [a] and [b] share a cell.
bool overlaps(CellArea a, CellArea b) =>
    a.firstRow <= b.lastRow &&
    b.firstRow <= a.lastRow &&
    a.firstColumn <= b.lastColumn &&
    b.firstColumn <= a.lastColumn;

final RegExp _cell = RegExp(r'^([A-Z]{1,3})([1-9][0-9]{0,6})$');

/// The cell written as [reference], such as `B3`, counted from 0. Throws
/// [ArgumentError], naming [argument], when it is not a cell inside a sheet.
({int row, int column}) cellOf(String reference, String argument) {
  final match = _cell.firstMatch(reference);
  if (match != null) {
    final row = int.parse(match.group(2)!) - 1;
    final column = _columnIndex(match.group(1)!);
    if (row < maxRows && column < maxColumns) {
      return (row: row, column: column);
    }
  }
  throw ArgumentError.value(reference, argument, 'not a cell');
}

/// The `A1:C3` text of [area].
String referenceOf(CellArea area) =>
    '${columnName(area.firstColumn)}${area.firstRow + 1}:'
    '${columnName(area.lastColumn)}${area.lastRow + 1}';

int _columnIndex(String name) =>
    name.codeUnits.fold(0, (index, unit) => index * 26 + unit - 0x40) - 1;
