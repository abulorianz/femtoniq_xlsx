import 'xlsx_cell.dart';
import 'xlsx_date_value.dart';
import 'xlsx_format.dart';
import 'xlsx_formula.dart';
import 'xlsx_freeze.dart';
import 'xlsx_limits.dart';
import 'xlsx_merges.dart';
import 'xlsx_page.dart';
import 'xlsx_range.dart';
import 'xlsx_reference.dart';
import 'xlsx_sheet.dart';
import 'xlsx_style.dart';
import 'xlsx_style_sheet.dart';
import 'xlsx_xml.dart';

/// The XML of one worksheet.
String worksheetXml(XlsxSheet sheet, XlsxStyleSheet styles) {
  if (sheet.rows.length > maxRows) {
    throw ArgumentError.value(sheet.rows.length, 'rows', 'too many rows');
  }
  final printSetup = sheet.printSetup;
  final fitToPage = printSetup?.fitToWidth ?? false;
  final out = StringBuffer(
    '<worksheet xmlns="$spreadsheetNamespace">'
    '${fitToPage ? '<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>' : ''}'
    '<sheetViews><sheetView workbookViewId="0"'
    '${sheet.rightToLeft ? ' rightToLeft="1"' : ''}>'
    '${freezeXml(sheet.freezeRows, sheet.freezeColumns)}'
    '</sheetView></sheetViews>',
  );
  if (sheet.columnWidths.isNotEmpty) {
    if (sheet.columnWidths.length > maxColumns) {
      throw ArgumentError.value(
        sheet.columnWidths.length,
        'columnWidths',
        'too many columns',
      );
    }
    out.write('<cols>');
    for (var i = 0; i < sheet.columnWidths.length; i++) {
      final width = sheet.columnWidths[i];
      if (width < 0 || width > maxColumnWidth) {
        throw ArgumentError.value(width, 'columnWidths', 'not from 0 to 255');
      }
      out.write(
        '<col min="${i + 1}" max="${i + 1}" '
        'width="$width" customWidth="1"/>',
      );
    }
    out.write('</cols>');
  }
  final areas = mergedAreas(sheet.merges, sheet.rows);
  _writeRows(out, sheet, _coveredStyles(sheet, areas, styles), styles);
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
  if (printSetup != null) out.write(pageXml(printSetup));
  out.write('</worksheet>');
  return out.toString();
}

/// Style indexes by row and column for the cells hidden under a styled merge,
/// so its borders and fill reach the whole of it.
Map<int, Map<int, int>> _coveredStyles(
  XlsxSheet sheet,
  List<CellArea> areas,
  XlsxStyleSheet styles,
) {
  final covered = <int, Map<int, int>>{};
  for (final area in areas) {
    if (area.firstRow >= sheet.rows.length) continue;
    final row = sheet.rows[area.firstRow];
    if (area.firstColumn >= row.length) continue;
    final first = row[area.firstColumn];
    if (first == null) continue;
    final style = first.style ?? _rowStyle(sheet, area.firstRow);
    final index = styles.indexOf(
      style,
      formatCode: style.format?.code ?? 'General',
    );
    if (index == 0) continue;
    for (var r = area.firstRow; r <= area.lastRow; r++) {
      final columns = covered.putIfAbsent(r, () => <int, int>{});
      for (var c = area.firstColumn; c <= area.lastColumn; c++) {
        columns[c] = index;
      }
    }
  }
  return covered;
}

void _writeRows(
  StringBuffer out,
  XlsxSheet sheet,
  Map<int, Map<int, int>> covered,
  XlsxStyleSheet styles,
) {
  final count = covered.keys.fold(
    sheet.rows.length,
    (count, row) => row >= count ? row + 1 : count,
  );
  out.write('<sheetData>');
  for (var r = 0; r < count; r++) {
    final row = r < sheet.rows.length ? sheet.rows[r] : const <XlsxCell?>[];
    if (row.length > maxColumns) {
      throw ArgumentError.value(row.length, 'row', 'too many columns');
    }
    final merged = covered[r] ?? const <int, int>{};
    final width = merged.keys.fold(
      row.length,
      (width, column) => column >= width ? column + 1 : width,
    );
    final rowStyle = _rowStyle(sheet, r);
    out.write('<row r="${r + 1}">');
    for (var c = 0; c < width; c++) {
      final cell = c < row.length ? row[c] : null;
      final reference = '${columnName(c)}${r + 1}';
      if (cell != null) {
        out.write(_cell(cell, reference, rowStyle, styles));
      } else if (merged[c] != null) {
        out.write('<c r="$reference" s="${merged[c]}"/>');
      }
    }
    out.write('</row>');
  }
  out.write('</sheetData>');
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
