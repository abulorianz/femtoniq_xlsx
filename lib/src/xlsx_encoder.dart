import 'dart:convert' show utf8;
import 'dart:typed_data' show Uint8List;

import 'package:archive/archive.dart';

import 'xlsx_cell.dart';
import 'xlsx_sheet.dart';

// Excel's own limits; more is refused, never cut.
const int _maxRows = 1048576;
const int _maxColumns = 16384;
const int _maxText = 32767;
const int _maxSheetName = 31;
const int _maxColumnWidth = 255;

// Excel keeps this sheet name for itself, in any letter case.
const String _reservedName = 'history';

const String _xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
const String _main =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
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
  final styles = _Styles();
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
    '<workbook xmlns="$_main" xmlns:r="$_relations"><sheets>'
        '${_each(sheets, (i) => '<sheet name="${_escape(sheets[i - 1].name)}" sheetId="$i" r:id="rId$i"/>')}'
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

String _worksheet(XlsxSheet sheet, _Styles styles) {
  if (sheet.rows.length > _maxRows) {
    throw ArgumentError.value(sheet.rows.length, 'rows', 'too many rows');
  }
  final out = StringBuffer(
    '<worksheet xmlns="$_main"><sheetViews><sheetView workbookViewId="0"'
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
    final bold = sheet.boldRows.contains(r);
    out.write('<row r="${r + 1}">');
    for (var c = 0; c < row.length; c++) {
      final cell = row[c];
      if (cell == null) continue;
      final reference = '${_column(c)}${r + 1}';
      switch (cell) {
        case XlsxNumber() when cell.fitsExcel:
          final style = styles.of(bold: bold, scale: cell.scale);
          out.write('<c r="$reference" s="$style"><v>${cell.value}</v></c>');
        case XlsxNumber(:final value) || XlsxText(:final value):
          if (value.length > _maxText) {
            throw ArgumentError.value(value.length, 'text', 'cell too long');
          }
          out.write(
            '<c r="$reference" s="${styles.of(bold: bold)}" t="inlineStr">'
            '<is><t xml:space="preserve">${_escape(value)}</t></is></c>',
          );
      }
    }
    out.write('</row>');
  }
  out.write('</sheetData></worksheet>');
  return out.toString();
}

/// `A` … `Z`, `AA` … for a column counted from 0.
String _column(int index) {
  var name = '';
  for (var n = index; n >= 0; n = n ~/ 26 - 1) {
    name = '${String.fromCharCode(0x41 + n % 26)}$name';
  }
  return name;
}

/// The cell formats in use. Format 0 is plain; a number gets thousands
/// separators and exactly its own decimals.
final class _Styles {
  final List<(bool, int?)> _formats = <(bool, int?)>[(false, null)];

  int of({required bool bold, int? scale}) {
    final key = (bold, scale);
    final found = _formats.indexOf(key);
    if (found >= 0) return found;
    _formats.add(key);
    return _formats.length - 1;
  }

  // Built-in format 3 is `#,##0`; custom formats start at 164.
  static int _numberFormat(int? scale) => switch (scale) {
    null => 0,
    0 => 3,
    final decimals => 163 + decimals,
  };

  String xml() {
    final custom = <int>{
      for (final (_, scale) in _formats)
        if (scale != null && scale > 0) scale,
    };
    final numberFormats = custom.isEmpty
        ? ''
        : '<numFmts count="${custom.length}">'
              '${custom.map((scale) => '<numFmt numFmtId="${_numberFormat(scale)}" formatCode="#,##0.${'0' * scale}"/>').join()}'
              '</numFmts>';
    final cells = _formats.map((format) {
      final (bold, scale) = format;
      return '<xf numFmtId="${_numberFormat(scale)}" fontId="${bold ? 1 : 0}" '
          'fillId="0" borderId="0" xfId="0" applyNumberFormat="1" '
          'applyFont="1"/>';
    }).join();
    return '<styleSheet xmlns="$_main">$numberFormats'
        '<fonts count="2">'
        '<font><sz val="11"/><name val="Calibri"/></font>'
        '<font><b/><sz val="11"/><name val="Calibri"/></font>'
        '</fonts>'
        '<fills count="2"><fill><patternFill patternType="none"/></fill>'
        '<fill><patternFill patternType="gray125"/></fill></fills>'
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/>'
        '</border></borders>'
        '<cellStyleXfs count="1">'
        '<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '<cellXfs count="${_formats.length}">$cells</cellXfs>'
        '<cellStyles count="1">'
        '<cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
        '</styleSheet>';
  }
}

// What XML 1.0 cannot hold at all.
final RegExp _notXml = RegExp(
  r'[\x00-\x08\x0B\x0C\x0E-\x1F\uD800-\uDFFF￾￿]',
  unicode: true,
);

// Excel reads `_x0041_` as the character U+0041; a typed one stays typed.
final RegExp _excelEscape = RegExp(r'_(?=x[0-9A-Fa-f]{4}_)');

String _escape(String text) => text
    .replaceAll(_notXml, '')
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll(_excelEscape, '_x005F_')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
