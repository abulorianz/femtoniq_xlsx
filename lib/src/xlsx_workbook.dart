import 'xlsx_limits.dart';
import 'xlsx_range.dart';
import 'xlsx_reference.dart';
import 'xlsx_sheet.dart';
import 'xlsx_xml.dart';

/// The XML of `workbook.xml`: the sheets and the names Excel reads to know
/// what is filtered and what is repeated on print.
String workbookXml(
  List<XlsxSheet> sheets, {
  required String relations,
  required bool calculates,
}) {
  final list = StringBuffer();
  final names = StringBuffer();
  for (var i = 0; i < sheets.length; i++) {
    final sheet = sheets[i];
    list.write(
      '<sheet name="${escapeXml(sheet.name)}" sheetId="${i + 1}" '
      'r:id="rId${i + 1}"/>',
    );
    final filter = sheet.filter;
    if (filter != null) {
      names.write(
        '<definedName name="_xlnm._FilterDatabase" localSheetId="$i" '
        'hidden="1">${_absolute(sheet.name, areaOf(filter))}</definedName>',
      );
    }
    final repeat = sheet.printSetup?.repeatRows ?? 0;
    checkRepeatRows(repeat);
    if (repeat > 0) {
      final rows = escapeXml('${_quoted(sheet.name)}!\$1:\$$repeat');
      names.write(
        '<definedName name="_xlnm.Print_Titles" localSheetId="$i">'
        '$rows</definedName>',
      );
    }
  }
  return '<workbook xmlns="$spreadsheetNamespace" xmlns:r="$relations">'
      '<sheets>$list</sheets>'
      '${names.isEmpty ? '' : '<definedNames>$names</definedNames>'}'
      '${calculates ? '<calcPr fullCalcOnLoad="1"/>' : ''}'
      '</workbook>';
}

/// Throws [ArgumentError] when [rows] rows cannot be repeated on print.
void checkRepeatRows(int rows) {
  if (rows < 0 || rows > maxRows) {
    throw ArgumentError.value(rows, 'repeatRows', 'not inside a sheet');
  }
}

/// `'Sheet'!$A$1:$C$3`, escaped for XML.
String _absolute(String sheet, CellArea area) => escapeXml(
  '${_quoted(sheet)}!\$${columnName(area.firstColumn)}\$${area.firstRow + 1}'
  ':\$${columnName(area.lastColumn)}\$${area.lastRow + 1}',
);

String _quoted(String sheet) => "'${sheet.replaceAll("'", "''")}'";
