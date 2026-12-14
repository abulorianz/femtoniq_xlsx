import 'xlsx_limits.dart';
import 'xlsx_reference.dart';

/// The `sheetView` children that keep the first [rows] and [columns] in place.
/// Empty when both are zero.
String freezeXml(int rows, int columns) {
  if (rows < 0 || rows >= maxRows) {
    throw ArgumentError.value(rows, 'freezeRows', 'not inside a sheet');
  }
  if (columns < 0 || columns >= maxColumns) {
    throw ArgumentError.value(columns, 'freezeColumns', 'not inside a sheet');
  }
  if (rows == 0 && columns == 0) return '';
  final pane = rows == 0
      ? 'topRight'
      : columns == 0
      ? 'bottomLeft'
      : 'bottomRight';
  return '<pane${columns == 0 ? '' : ' xSplit="$columns"'}'
      '${rows == 0 ? '' : ' ySplit="$rows"'}'
      ' topLeftCell="${columnName(columns)}${rows + 1}"'
      ' activePane="$pane" state="frozen"/>'
      '<selection pane="$pane"/>';
}
