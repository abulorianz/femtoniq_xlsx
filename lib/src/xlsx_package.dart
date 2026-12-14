import 'xlsx_limits.dart';
import 'xlsx_sheet.dart';
import 'xlsx_style_sheet.dart';
import 'xlsx_workbook.dart';

// Excel keeps this sheet name for itself, in any letter case.
const String _reservedName = 'history';

/// The first line of every XML part.
const String xmlDeclaration =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

/// The namespace of the relationships between office parts.
const String officeRelations =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const String _package = 'http://schemas.openxmlformats.org/package/2006';

/// The namespace of a relationships part.
const String packageRelations = '$_package/relationships';
const String _contentType =
    'application/vnd.openxmlformats-officedocument.spreadsheetml';

const String _vmlType =
    '<Default Extension="vml" ContentType='
    '"application/vnd.openxmlformats-officedocument.vmlDrawing"/>';

const String _imageTypes =
    '<Default Extension="png" ContentType="image/png"/>'
    '<Default Extension="jpeg" ContentType="image/jpeg"/>';

const String _officeType = 'application/vnd.openxmlformats-officedocument';

String _drawingTypes(List<XlsxSheet> sheets) {
  final out = StringBuffer();
  var charts = 0;
  for (var i = 0; i < sheets.length; i++) {
    final sheet = sheets[i];
    if (sheet.images.isEmpty && sheet.charts.isEmpty) continue;
    out.write(
      '<Override PartName="/xl/drawings/drawing${i + 1}.xml" '
      'ContentType="$_officeType.drawing+xml"/>',
    );
    for (var j = 0; j < sheet.charts.length; j++) {
      out.write(
        '<Override PartName="/xl/charts/chart${++charts}.xml" '
        'ContentType="$_officeType.drawingml.chart+xml"/>',
      );
    }
  }
  return out.toString();
}

/// Where the worksheet numbered [number], from 1, is stored.
String worksheetPath(int number) => 'xl/worksheets/sheet$number.xml';

/// Every part but the worksheets, by path. Only what describes [sheets] is
/// read, never their rows.
Map<String, String> packageParts(
  List<XlsxSheet> sheets,
  XlsxStyleSheet styles, {
  required bool calculates,
}) => <String, String>{
  '[Content_Types].xml':
      '<Types xmlns="$_package/content-types">'
      '<Default Extension="rels" ContentType='
      '"application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '${sheets.any((sheet) => sheet.comments.isNotEmpty) ? _vmlType : ''}'
      '${sheets.any((sheet) => sheet.images.isNotEmpty) ? _imageTypes : ''}'
      '${_drawingTypes(sheets)}'
      '<Override PartName="/xl/workbook.xml" '
      'ContentType="$_contentType.sheet.main+xml"/>'
      '<Override PartName="/xl/styles.xml" '
      'ContentType="$_contentType.styles+xml"/>'
      '${_each(sheets, (i) => '<Override PartName="/${worksheetPath(i)}" ContentType="$_contentType.worksheet+xml"/>')}'
      '${_each(sheets, (i) => sheets[i - 1].comments.isEmpty ? '' : '<Override PartName="/xl/comments$i.xml" ContentType="$_contentType.comments+xml"/>')}'
      '</Types>',
  '_rels/.rels':
      '<Relationships xmlns="$_package/relationships">'
      '<Relationship Id="rId1" Type="$officeRelations/officeDocument" '
      'Target="xl/workbook.xml"/>'
      '</Relationships>',
  'xl/workbook.xml': workbookXml(
    sheets,
    relations: officeRelations,
    calculates: calculates,
  ),
  'xl/_rels/workbook.xml.rels':
      '<Relationships xmlns="$_package/relationships">'
      '${_each(sheets, (i) => '<Relationship Id="rId$i" Type="$officeRelations/worksheet" Target="worksheets/sheet$i.xml"/>')}'
      '<Relationship Id="rId${sheets.length + 1}" '
      'Type="$officeRelations/styles" Target="styles.xml"/>'
      '</Relationships>',
  'xl/styles.xml': styles.xml(),
};

/// Throws [ArgumentError] when Excel would not take [name], then adds it to
/// [seen], which holds the names before it in lower case.
void checkSheetName(String name, Set<String> seen) {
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

/// [part] for every sheet, numbered from 1.
String _each(List<XlsxSheet> sheets, String Function(int number) part) =>
    <String>[for (var i = 1; i <= sheets.length; i++) part(i)].join();
