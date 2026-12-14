import 'dart:convert' show utf8;
import 'dart:typed_data' show Uint8List;

import 'package:archive/archive.dart';

import 'xlsx_cell.dart';
import 'xlsx_date_value.dart';
import 'xlsx_format.dart';
import 'xlsx_sheet.dart';
import 'xlsx_style.dart';
import 'xlsx_style_sheet.dart';
import 'xlsx_xml.dart';

// Excel's own limits; more is refused, never cut.
const int _maxRows = 1048576;
const int _maxColumns = 16384;
const int _maxText = 32767;
const int _maxSheetName = 31;
const int _maxColumnWidth = 255;

// Excel keeps this sheet name for itself, in any letter case.
const String _reservedName = 'history';

const String _xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
const String _relations =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const String _package = 'http://schemas.openxmlformats.org/package/2006';
const String _contentType =
    'application/vnd.openxmlformats-officedocument.spreadsheetml';

/// The workbook holding [sheets], as the bytes of an `.xlsx` file.
///
/// The same input gives the same bytes. Throws [ArgumentError] for what
/// Excel would refuse to open.
Uint8List encodeXlsx(List<XlsxSheet> sheets) {
  _checkNames(sheets);
  final styles = XlsxStyleSheet();
  final worksheets = <String>[
    for (final sheet in sheets) _worksheet(sheet, styles),
  ];
  final archive = Archive();
  void add(String path, String content) =>
      archive.addFile(ArchiveFile.bytes(path, utf8.encode('$_xml$content')));

  add(
    '[Content_Types].xml',
    '<Types xmlns="$_package/content-types">'
        '<Default Extension="rels" ContentType='
        '"application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" '
        'ContentType="$_contentType.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" '
        'ContentType="$_contentType.styles+xml"/>'
        '${_each(sheets, (i) => '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$_contentType.worksheet+xml"/>')}'
        '</Types>',
  );
  add(
    '_rels/.rels',
    '<Relationships xmlns="$_package/relationships">'
        '<Relationship Id="rId1" Type="$_relations/officeDocument" '
        'Target="xl/workbook.xml"/>'
        '</Relationships>',
  );
  add(
    'xl/workbook.xml',
    '<workbook xmlns="$spreadsheetNamespace" xmlns:r="$_relations"><sheets>'
        '${_each(sheets, (i) => '<sheet name="${escapeXml(sheets[i - 1].name)}" sheetId="$i" r:id="rId$i"/>')}'
        '</sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships xmlns="$_package/relationships">'
        '${_each(sheets, (i) => '<Relationship Id="rId$i" Type="$_relations/worksheet" Target="worksheets/sheet$i.xml"/>')}'
        '<Relationship Id="rId${sheets.length + 1}" '
        'Type="$_relations/styles" Target="styles.xml"/>'
        '</Relationships>',
  );
  add('xl/styles.xml', styles.xml());
  for (var i = 0; i < worksheets.length; i++) {
    add('xl/worksheets/sheet${i + 1}.xml', worksheets[i]);
  }
  // A fixed entry time, so nothing but the content decides the bytes.
  return ZipEncoder().encodeBytes(archive, modified: DateTime.utc(2000));
}

/// [part] for every sheet, numbered from 1.
String _each(List<XlsxSheet> sheets, String Function(int number) part) =>
    <String>[for (var i = 1; i <= sheets.length; i++) part(i)].join();

void _checkNames(List<XlsxSheet> sheets) {
  if (sheets.isEmpty) {
    throw ArgumentError.value(sheets, 'sheets', 'a workbook needs a sheet');
  }
  final seen = <String>{};
  for (final sheet in sheets) {
    final name = sheet.name;
    if (name.trim().isEmpty ||
        name.length > _maxSheetName ||
        name.startsWith("'") ||
        name.endsWith("'") ||
        name.contains(RegExp(r'[\[\]:*?/\\]')) ||
        name.toLowerCase() == _reservedName ||
        !seen.add(name.toLowerCase())) {
      throw ArgumentError.value(name, 'name', 'not a sheet name Excel takes');
    }
  }
}

String _worksheet(XlsxSheet sheet, XlsxStyleSheet styles) {
  if (sheet.rows.length > _maxRows) {
    throw ArgumentError.value(sheet.rows.length, 'rows', 'too many rows');
  }
  final out = StringBuffer(
    '<worksheet xmlns="$spreadsheetNamespace"><sheetViews><sheetView workbookViewId="0"'
    '${sheet.rightToLeft ? ' rightToLeft="1"' : ''}/></sheetViews>',
  );
  if (sheet.columnWidths.isNotEmpty) {
    if (sheet.columnWidths.length > _maxColumns) {
      throw ArgumentError.value(
        sheet.columnWidths.length,
        'columnWidths',
        'too many columns',
      );
    }
    out.write('<cols>');
    for (var i = 0; i < sheet.columnWidths.length; i++) {
      final width = sheet.columnWidths[i];
      if (width < 0 || width > _maxColumnWidth) {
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
    if (row.length > _maxColumns) {
      throw ArgumentError.value(row.length, 'row', 'too many columns');
    }
    final rowStyle = _rowStyle(sheet, r);
    out.write('<row r="${r + 1}">');
    for (var c = 0; c < row.length; c++) {
      final cell = row[c];
      if (cell == null) continue;
      out.write(_cell(cell, '${_column(c)}${r + 1}', rowStyle, styles));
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
  if (text.length > _maxText) {
    throw ArgumentError.value(text.length, 'text', 'cell too long');
  }
  final index = styles.indexOf(style, formatCode: format?.code ?? 'General');
  return '<c r="$reference" s="$index" t="inlineStr">'
      '<is><t xml:space="preserve">${escapeXml(text)}</t></is></c>';
}

/// Thousands separators and exactly the decimals the number has.
String _ownDecimals(int scale) => scale == 0 ? '#,##0' : '#,##0.${'0' * scale}';

/// `A` … `Z`, `AA` … for a column counted from 0.
String _column(int index) {
  var name = '';
  for (var n = index; n >= 0; n = n ~/ 26 - 1) {
    name = '${String.fromCharCode(0x41 + n % 26)}$name';
  }
  return name;
}
