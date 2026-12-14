import 'dart:convert' show utf8;
import 'dart:typed_data' show Uint8List;

import 'package:archive/archive.dart';

import 'xlsx_limits.dart';
import 'xlsx_sheet.dart';
import 'xlsx_style_sheet.dart';
import 'xlsx_worksheet.dart';
import 'xlsx_xml.dart';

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
    for (final sheet in sheets) worksheetXml(sheet, styles),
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
        name.length > maxSheetName ||
        name.startsWith("'") ||
        name.endsWith("'") ||
        name.contains(RegExp(r'[\[\]:*?/\\]')) ||
        name.toLowerCase() == _reservedName ||
        !seen.add(name.toLowerCase())) {
      throw ArgumentError.value(name, 'name', 'not a sheet name Excel takes');
    }
  }
}
