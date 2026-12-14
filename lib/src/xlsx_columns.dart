import 'xlsx_cell.dart';
import 'xlsx_limits.dart';
import 'xlsx_range.dart';
import 'xlsx_sheet.dart';
import 'xlsx_style.dart';

/// The `cols` element: the widths given by the caller, then an estimate for
/// the other columns when the sheet asks for one. Empty when there are none.
String columnsXml(
  XlsxSheet sheet,
  List<CellArea> merges,
  XlsxStyle Function(int row) rowStyle,
) {
  final given = sheet.columnWidths;
  if (given.length > maxColumns) {
    throw ArgumentError.value(given.length, 'columnWidths', 'too many columns');
  }
  final widths = <int, int>{
    if (sheet.autoWidth) ..._estimates(sheet, merges, rowStyle),
  };
  for (var i = 0; i < given.length; i++) {
    final width = given[i];
    if (width < 0 || width > maxColumnWidth) {
      throw ArgumentError.value(width, 'columnWidths', 'not from 0 to 255');
    }
    widths[i] = width;
  }
  if (widths.isEmpty) return '';
  final columns = widths.keys.toList()..sort();
  final items = <String>[
    for (final i in columns)
      '<col min="${i + 1}" max="${i + 1}" width="${widths[i]}" '
          'customWidth="1"/>',
  ];
  return '<cols>${items.join()}</cols>';
}

// Room around the text, and for the filter button on a header.
const int _padding = 2;
const int _filterButton = 3;

Map<int, int> _estimates(
  XlsxSheet sheet,
  List<CellArea> merges,
  XlsxStyle Function(int row) rowStyle,
) {
  // A text merged across columns must not widen the first one.
  final spanning = <(int, int)>{
    for (final area in merges)
      if (area.lastColumn > area.firstColumn) (area.firstRow, area.firstColumn),
  };
  final filter = sheet.filter == null ? null : areaOf(sheet.filter!);
  final widths = <int, int>{};
  for (var r = 0; r < sheet.rows.length; r++) {
    final row = sheet.rows[r];
    for (var c = 0; c < row.length && c < maxColumns; c++) {
      final cell = row[c];
      if (cell == null || spanning.contains((r, c))) continue;
      final length = _length(cell);
      if (length == 0) continue;
      final font = (cell.style ?? rowStyle(r)).font ?? const XlsxFont();
      final scale = font.size / 11 * (font.bold ? 1.1 : 1);
      final button =
          filter != null &&
              r == filter.firstRow &&
              c >= filter.firstColumn &&
              c <= filter.lastColumn
          ? _filterButton
          : 0;
      var width = (length * scale).ceil() + _padding + button;
      if (width > maxColumnWidth) width = maxColumnWidth;
      if (width > (widths[c] ?? 0)) widths[c] = width;
    }
  }
  return widths;
}

/// About how many characters [cell] shows; 0 when it cannot be known.
int _length(XlsxCell cell) => switch (cell) {
  XlsxText(:final value) => _longestLine(value),
  XlsxNumber(:final value) => _numberLength(value, cell.style),
  XlsxDate() => 10,
  XlsxDateTime() => 16,
  XlsxFormula() => 0,
};

int _longestLine(String text) => text.split('\n').fold(0, (longest, line) {
  final length = line.runes.length;
  return length > longest ? length : longest;
});

final RegExp _quotedText = RegExp('"([^"]*)"');

int _numberLength(String value, XlsxStyle? style) {
  final point = value.indexOf('.');
  final whole = (point < 0 ? value : value.substring(0, point)).replaceFirst(
    '-',
    '',
  );
  final separators = (whole.length - 1) ~/ 3;
  // What a custom format adds in quotes, such as a currency.
  final code = style?.format?.code ?? '';
  final added = _quotedText
      .allMatches(code)
      .fold(0, (total, match) => total + match.group(1)!.length + 1);
  return value.length + separators + added;
}
