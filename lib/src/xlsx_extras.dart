import 'xlsx_conditional_xml.dart';
import 'xlsx_notes_xml.dart';
import 'xlsx_package.dart';
import 'xlsx_protection_xml.dart';
import 'xlsx_sheet.dart';
import 'xlsx_style_sheet.dart';
import 'xlsx_validation_xml.dart';
import 'xlsx_xml.dart';

/// What a sheet needs beyond its cells: elements of its XML and parts of its
/// own. Building it checks all of it.
final class SheetExtras {
  const SheetExtras._({
    this.protection = '',
    this.rules = '',
    this.drawing = '',
    this.refersOut = false,
    this.parts = const <String, String>{},
  });

  /// For [sheet], which follows the sheets [before] it.
  factory SheetExtras.of(
    XlsxSheet sheet,
    List<XlsxSheet> before,
    XlsxStyleSheet styles,
  ) {
    final number = before.length + 1;
    final protection = protectionXml(sheet.protection);
    final formats = conditionalFormatsXml(sheet.conditionalFormats, styles);
    final validations = validationsXml(sheet.validations);
    final relations = StringBuffer();
    final parts = <String, String>{};
    final links = StringBuffer();
    final cells = linkCells(sheet.links);
    for (var i = 0; i < cells.length; i++) {
      final id = 'rIdLink${i + 1}';
      links.write('<hyperlink ref="${cells[i]}" r:id="$id"/>');
      relations.write(
        '<Relationship Id="$id" Type="$officeRelations/hyperlink" '
        'Target="${escapeXml(sheet.links[i].url)}" TargetMode="External"/>',
      );
    }
    var drawing = '';
    if (sheet.comments.isNotEmpty) {
      parts['xl/comments$number.xml'] =
          '$xmlDeclaration${commentsXml(sheet.comments)}';
      // VML is not declared as XML.
      parts['xl/drawings/vmlDrawing$number.vml'] = commentShapesVml(
        sheet.comments,
        before.fold(1, (block, s) => block + shapeBlocks(s.comments.length)),
      );
      drawing = '<legacyDrawing r:id="rIdShapes"/>';
      relations.write(
        '<Relationship Id="rIdComments" Type="$officeRelations/comments" '
        'Target="../comments$number.xml"/>'
        '<Relationship Id="rIdShapes" Type="$officeRelations/vmlDrawing" '
        'Target="../drawings/vmlDrawing$number.vml"/>',
      );
    }
    if (relations.isNotEmpty) {
      parts['xl/worksheets/_rels/sheet$number.xml.rels'] =
          '$xmlDeclaration<Relationships xmlns="$packageRelations">'
          '$relations</Relationships>';
    }
    return SheetExtras._(
      protection: protection,
      rules:
          '$formats$validations'
          '${links.isEmpty ? '' : '<hyperlinks>$links</hyperlinks>'}',
      drawing: drawing,
      refersOut: relations.isNotEmpty,
      parts: parts,
    );
  }

  /// Follows `sheetData`.
  final String protection;

  /// Follows the merged cells.
  final String rules;

  /// Follows the page setup.
  final String drawing;

  /// Whether the worksheet refers to other parts.
  final bool refersOut;

  /// The parts of this sheet besides the worksheet, whole, by path.
  final Map<String, String> parts;
}
