import 'dart:typed_data' show Uint8List;

import 'xlsx_chart_xml.dart';
import 'xlsx_conditional_xml.dart';
import 'xlsx_drawing_xml.dart';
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
    this.media = const <String, Uint8List>{},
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
    final media = <String, Uint8List>{};
    if (sheet.images.isNotEmpty || sheet.charts.isNotEmpty) {
      _addDrawing(sheet, before, parts, media);
      drawing = '<drawing r:id="rIdDrawing"/>';
      relations.write(
        '<Relationship Id="rIdDrawing" Type="$officeRelations/drawing" '
        'Target="../drawings/drawing$number.xml"/>',
      );
    }
    if (sheet.comments.isNotEmpty) {
      parts['xl/comments$number.xml'] =
          '$xmlDeclaration${commentsXml(sheet.comments)}';
      // VML is not declared as XML.
      parts['xl/drawings/vmlDrawing$number.vml'] = commentShapesVml(
        sheet.comments,
        before.fold(1, (block, s) => block + shapeBlocks(s.comments.length)),
      );
      drawing += '<legacyDrawing r:id="rIdShapes"/>';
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
      media: media,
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

  /// The pictures of this sheet, by path.
  final Map<String, Uint8List> media;
}

/// Adds the drawing of [sheet] with its charts to [parts], and its pictures
/// to [media]. Both are numbered after those of the sheets [before] it.
void _addDrawing(
  XlsxSheet sheet,
  List<XlsxSheet> before,
  Map<String, String> parts,
  Map<String, Uint8List> media,
) {
  final number = before.length + 1;
  var image = before.fold(0, (total, s) => total + s.images.length);
  var chart = before.fold(0, (total, s) => total + s.charts.length);
  final anchors = StringBuffer();
  final relations = StringBuffer();
  var id = 0;
  for (final picture in sheet.images) {
    final file = 'image${++image}.${imageExtension(picture.bytes)}';
    final relation = 'rId${++id}';
    anchors.write(
      pictureAnchorXml(
        picture.cell,
        picture.width,
        picture.height,
        id,
        relation,
      ),
    );
    relations.write(
      '<Relationship Id="$relation" Type="$officeRelations/image" '
      'Target="../media/$file"/>',
    );
    media['xl/media/$file'] = picture.bytes;
  }
  for (final one in sheet.charts) {
    final relation = 'rId${++id}';
    anchors.write(
      chartAnchorXml(one.cell, one.width, one.height, id, relation),
    );
    relations.write(
      '<Relationship Id="$relation" Type="$officeRelations/chart" '
      'Target="../charts/chart${++chart}.xml"/>',
    );
    parts['xl/charts/chart$chart.xml'] =
        '$xmlDeclaration${chartXml(one, sheet.name)}';
  }
  parts['xl/drawings/drawing$number.xml'] =
      '$xmlDeclaration${drawingXml(anchors.toString(), officeRelations)}';
  parts['xl/drawings/_rels/drawing$number.xml.rels'] =
      '$xmlDeclaration<Relationships xmlns="$packageRelations">'
      '$relations</Relationships>';
}
