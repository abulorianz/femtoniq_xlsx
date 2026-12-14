import 'xlsx_cell.dart';
import 'xlsx_date_value.dart';
import 'xlsx_format.dart';
import 'xlsx_limits.dart';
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
  final out = StringBuffer(
    '<worksheet xmlns="$spreadsheetNamespace"><sheetViews><sheetView workbookViewId="0"'
    '${sheet.rightToLeft ? ' rightToLeft="1"' : ''}/></sheetViews>',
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
  out.write('<sheetData>');
  for (var r = 0; r < sheet.rows.length; r++) {
    final row = sheet.rows[r];
    if (row.length > maxColumns) {
      throw ArgumentError.value(row.length, 'row', 'too many columns');
    }
    final rowStyle = _rowStyle(sheet, r);
    out.write('<row r="${r + 1}">');
    for (var c = 0; c < row.length; c++) {
      final cell = row[c];
      if (cell == null) continue;
      out.write(_cell(cell, '${columnName(c)}${r + 1}', rowStyle, styles));
    }
    out.write('</row>');
  }
  out.write('</sheetData></worksheet>');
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
  // `number` is null for what can only be stored as text.
  final (String? number, String text, String ownFormat) = switch (cell) {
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
