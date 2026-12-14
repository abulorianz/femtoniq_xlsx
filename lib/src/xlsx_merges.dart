import 'xlsx_cell.dart';
import 'xlsx_range.dart';

// Every covered cell of a styled merge is written, so the size is bounded.
const int _maxMergedCells = 1000000;

/// The areas of [ranges], checked against each other and against [rows].
///
/// Throws [ArgumentError] for a single cell, an overlap, or a value in a
/// covered cell, which Excel would discard.
List<CellArea> mergedAreas(List<XlsxRange> ranges, List<List<XlsxCell?>> rows) {
  final areas = ranges.map(areaOf).toList()
    ..sort((a, b) => a.firstRow.compareTo(b.firstRow));
  for (var i = 0; i < areas.length; i++) {
    final area = areas[i];
    final size =
        (area.lastRow - area.firstRow + 1) *
        (area.lastColumn - area.firstColumn + 1);
    if (size < 2 || size > _maxMergedCells) {
      _refuse(area, 'not 2 to $_maxMergedCells cells');
    }
    for (var j = i + 1; j < areas.length; j++) {
      final next = areas[j];
      if (next.firstRow > area.lastRow) break;
      if (next.firstColumn <= area.lastColumn &&
          area.firstColumn <= next.lastColumn) {
        _refuse(next, 'overlaps another merge');
      }
    }
    _checkCovered(area, rows);
  }
  return areas;
}

void _checkCovered(CellArea area, List<List<XlsxCell?>> rows) {
  for (var r = area.firstRow; r <= area.lastRow && r < rows.length; r++) {
    checkCoveredRow(area, r, rows[r]);
  }
}

/// Throws [ArgumentError] when [row], at [index] inside [area], holds a value
/// in a cell the merge hides.
void checkCoveredRow(CellArea area, int index, List<XlsxCell?> row) {
  for (var c = area.firstColumn; c <= area.lastColumn && c < row.length; c++) {
    final first = index == area.firstRow && c == area.firstColumn;
    if (!first && row[c] != null) {
      _refuse(area, 'has a value in a covered cell');
    }
  }
}

Never _refuse(CellArea area, String reason) =>
    throw ArgumentError.value(referenceOf(area), 'merges', reason);
