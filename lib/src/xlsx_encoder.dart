import 'dart:convert' show utf8;
import 'dart:typed_data' show Uint8List;

import 'package:archive/archive.dart';

import 'xlsx_cell.dart';
import 'xlsx_extras.dart';
import 'xlsx_package.dart';
import 'xlsx_sheet.dart';
import 'xlsx_style_sheet.dart';
import 'xlsx_worksheet.dart';

/// The workbook holding [sheets], as the bytes of an `.xlsx` file.
///
/// The same input gives the same bytes. Throws [ArgumentError] for what
/// Excel would refuse to open.
Uint8List encodeXlsx(List<XlsxSheet> sheets) {
  _checkNames(sheets);
  final styles = XlsxStyleSheet();
  final extras = <SheetExtras>[
    for (var i = 0; i < sheets.length; i++)
      SheetExtras.of(sheets[i], sheets.sublist(0, i), styles),
  ];
  final worksheets = <String>[
    for (var i = 0; i < sheets.length; i++)
      worksheetXml(sheets[i], styles, extras[i]),
  ];
  final calculates = sheets.any(
    (sheet) => sheet.rows.any((row) => row.any((cell) => cell is XlsxFormula)),
  );
  final archive = Archive();
  void addWhole(String path, String content) =>
      archive.addFile(ArchiveFile.bytes(path, utf8.encode(content)));
  void add(String path, String content) =>
      addWhole(path, '$xmlDeclaration$content');

  packageParts(sheets, styles, calculates: calculates).forEach(add);
  for (var i = 0; i < worksheets.length; i++) {
    add('xl/worksheets/sheet${i + 1}.xml', worksheets[i]);
    extras[i].parts.forEach(addWhole);
    extras[i].media.forEach(
      (path, bytes) => archive.addFile(ArchiveFile.bytes(path, bytes)),
    );
  }
  // A fixed entry time, so nothing but the content decides the bytes.
  return ZipEncoder().encodeBytes(archive, modified: DateTime.utc(2000));
}

void _checkNames(List<XlsxSheet> sheets) {
  if (sheets.isEmpty) {
    throw ArgumentError.value(sheets, 'sheets', 'a workbook needs a sheet');
  }
  final seen = <String>{};
  for (final sheet in sheets) {
    checkSheetName(sheet.name, seen);
  }
}
