import 'xlsx_cell.dart';
import 'xlsx_columns.dart';
import 'xlsx_date_value.dart';
import 'xlsx_extras.dart';
import 'xlsx_format.dart';
import 'xlsx_formula.dart';
import 'xlsx_freeze.dart';
import 'xlsx_limits.dart';
import 'xlsx_merges.dart';
import 'xlsx_package.dart';
import 'xlsx_page.dart';
import 'xlsx_range.dart';
import 'xlsx_reference.dart';
import 'xlsx_sheet.dart';
import 'xlsx_style.dart';
import 'xlsx_style_sheet.dart';
import 'xlsx_xml.dart';

/// The XML of one worksheet.
String worksheetXml(
  XlsxSheet sheet,
  XlsxStyleSheet styles,
  SheetExtras extras,
) {
  if (sheet.rows.length > maxRows) {
    throw ArgumentError.value(sheet.rows.length, 'rows', 'too many rows');
  }
  final areas = mergedAreas(sheet.merges, sheet.rows);
  final columns = columnsXml(sheet, areas, (row) => _rowStyle(sheet, row));
  final out = StringBuffer(worksheetHead(sheet, columns, extras));
  final covered = <int, Map<int, int>>{};
  for (final area in areas) {
    if (area.firstRow >= sheet.rows.length) continue;
    final row = sheet.rows[area.firstRow];
    final style = _rowStyle(sheet, area.firstRow);
    coverMerge(covered, area, row, style, styles);
  }
  final count = covered.keys.fold(
    sheet.rows.length,
    (count, row) => row >= count ? row + 1 : count,
  );
  for (var r = 0; r < count; r++) {
    final row = r < sheet.rows.length ? sheet.rows[r] : const <XlsxCell?>[];
    out.write(rowXml(r, row, _rowStyle(sheet, r), covered[r], styles));
  }
  out.write(worksheetTail(sheet, areas, extras));
  return out.toString();
}

/// What comes before the rows, up to the opening of `sheetData`.
/// [columns] is the `cols` element, or empty.
String worksheetHead(XlsxSheet sheet, String columns, SheetExtras extras) {
  final fitToPage = sheet.printSetup?.fitToWidth ?? false;
  return '<worksheet xmlns="$spreadsheetNamespace"'
      '${extras.refersOut ? ' xmlns:r="$officeRelations"' : ''}>'
      '${fitToPage ? '<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>' : ''}'
      '<sheetViews><sheetView workbookViewId="0"'
      '${sheet.rightToLeft ? ' rightToLeft="1"' : ''}>'
      '${freezeXml(sheet.freezeRows, sheet.freezeColumns)}'
      '</sheetView></sheetViews>'
      '$columns<sheetData>';
}

/// What comes after the rows.
String worksheetTail(
  XlsxSheet sheet,
  List<CellArea> areas,
  SheetExtras extras,
) {
  final out = StringBuffer('</sheetData>${extras.protection}');
  final filter = sheet.filter;
  if (filter != null) {
    out.write('<autoFilter ref="${referenceOf(areaOf(filter))}"/>');
  }
  if (areas.isNotEmpty) {
    out.write('<mergeCells count="${areas.length}">');
    for (final area in areas) {
      out.write('<mergeCell ref="${referenceOf(area)}"/>');
    }
    out.write('</mergeCells>');
  }
  out.write(extras.rules);
  final printSetup = sheet.printSetup;
  if (printSetup != null) out.write(pageXml(printSetup));
  out.write('${extras.drawing}</worksheet>');
  return out.toString();
}

/// Records in [covered] the style index of the cells [area] hides, so its
/// borders and fill reach the whole of it. [row] is the first row of [area].
void coverMerge(
  Map<int, Map<int, int>> covered,
  CellArea area,
  List<XlsxCell?> row,
  XlsxStyle rowStyle,
  XlsxStyleSheet styles,
) {
  if (area.firstColumn >= row.length) return;
  final first = row[area.firstColumn];
  if (first == null) return;
  final style = first.style ?? rowStyle;
  final index = styles.indexOf(
    style,
    formatCode: style.format?.code ?? 'General',
  );
  if (index == 0) return;
  for (var r = area.firstRow; r <= area.lastRow; r++) {
    final columns = covered.putIfAbsent(r, () => <int, int>{});
    for (var c = area.firstColumn; c <= area.lastColumn; c++) {
      columns[c] = index;
    }
  }
}

/// The XML of the row at [index]. [merged] holds the style indexes of the
/// cells in it that a merge hides.
String rowXml(
  int index,
  List<XlsxCell?> row,
  XlsxStyle rowStyle,
  Map<int, int>? merged,
  XlsxStyleSheet styles,
) {
  if (row.length > maxColumns) {
    throw ArgumentError.value(row.length, 'row', 'too many columns');
  }
  final hidden = merged ?? const <int, int>{};
  final width = hidden.keys.fold(
    row.length,
    (width, column) => column >= width ? column + 1 : width,
  );
  final out = StringBuffer('<row r="${index + 1}">');
  for (var c = 0; c < width; c++) {
    final cell = c < row.length ? row[c] : null;
    final reference = '${columnName(c)}${index + 1}';
    if (cell != null) {
      out.write(_cell(cell, reference, rowStyle, styles));
    } else if (hidden[c] != null) {
      out.write('<c r="$reference" s="${hidden[c]}"/>');
    }
  }
  out.write('</row>');
  return out.toString();
}

XlsxStyle _rowStyle(XlsxSheet sheet, int row) {
  final style = sheet.rowStyles[row];
  if (style != null) return style;
  // ignore: deprecated_member_use_from_same_package
  return sheet.boldRows.contains(row)
      ? const XlsxStyle(font: XlsxFont(bold: true))
      : const XlsxStyle();
}

String _cell(
  XlsxCell cell,
  String reference,
  XlsxStyle rowStyle,
  XlsxStyleSheet styles,
) {
  final style = cell.style ?? rowStyle;
  final format = style.format;
  if (cell is XlsxFormula) {
    final index = styles.indexOf(style, formatCode: format?.code ?? 'General');
    return '<c r="$reference" s="$index">'
        '<f>${formulaXml(cell.formula)}</f></c>';
  }
  // `number` is null for what can only be stored as text.
  final (String? number, String text, String ownFormat) = switch (cell) {
    XlsxFormula() => throw StateError('written above'),
    XlsxText(:final value) => (null, value, 'General'),
    XlsxNumber(:final value) when cell.fitsExcel => (
      value,
      value,
      _ownDecimals(cell.scale),
    ),
    XlsxNumber(:final value) => (null, value, 'General'),
    XlsxDate(:final value) => (
      excelSerial(value, withTime: false),
      isoDate(value),
      'yyyy-mm-dd',
    ),
    XlsxDateTime(:final value) => (
      excelSerial(value, withTime: true),
      isoDateTime(value),
      'yyyy-mm-dd hh:mm',
    ),
  };
  if (number != null && format != XlsxFormat.text) {
    final index = styles.indexOf(style, formatCode: format?.code ?? ownFormat);
    return '<c r="$reference" s="$index"><v>$number</v></c>';
  }
  if (text.length > maxText) {
    throw ArgumentError.value(text.length, 'text', 'cell too long');
  }
  final index = styles.indexOf(style, formatCode: format?.code ?? 'General');
  return '<c r="$reference" s="$index" t="inlineStr">'
      '<is><t xml:space="preserve">${escapeXml(text)}</t></is></c>';
}

/// Thousands separators and exactly the decimals the number has.
String _ownDecimals(int scale) => scale == 0 ? '#,##0' : '#,##0.${'0' * scale}';
