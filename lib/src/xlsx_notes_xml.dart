import 'xlsx_comment.dart';
import 'xlsx_hyperlink.dart';
import 'xlsx_limits.dart';
import 'xlsx_range.dart';
import 'xlsx_xml.dart';

// Excel's limit for the address of a link.
const int _maxUrl = 2079;
const Set<String> _schemes = <String>{'http', 'https', 'mailto'};

/// The cell of each link, checked. Throws [ArgumentError] for a bad address or
/// two links on one cell.
List<String> linkCells(List<XlsxHyperlink> links) {
  final seen = <String>{};
  return <String>[for (final link in links) _checkLink(link, seen)];
}

String _checkLink(XlsxHyperlink link, Set<String> seen) {
  cellOf(link.cell, 'links');
  if (!seen.add(link.cell)) {
    throw ArgumentError.value(link.cell, 'links', 'two on one cell');
  }
  final uri = Uri.tryParse(link.url);
  if (link.url.length > _maxUrl ||
      uri == null ||
      !_schemes.contains(uri.scheme)) {
    throw ArgumentError.value(link.url, 'url', 'not http, https or mailto');
  }
  return link.cell;
}

/// The `commentsN.xml` part.
String commentsXml(List<XlsxComment> comments) {
  final seen = <String>{};
  final authors = <String, int>{};
  final list = StringBuffer();
  for (final comment in comments) {
    cellOf(comment.cell, 'comments');
    if (!seen.add(comment.cell)) {
      throw ArgumentError.value(comment.cell, 'comments', 'two on one cell');
    }
    if (comment.text.isEmpty || comment.text.length > maxText) {
      throw ArgumentError.value(
        comment.cell,
        'comments',
        'not 1 to $maxText characters',
      );
    }
    final author = authors.putIfAbsent(comment.author, () => authors.length);
    list.write(
      '<comment ref="${comment.cell}" authorId="$author"><text>'
      '<r><t xml:space="preserve">${escapeXml(comment.text)}</t></r>'
      '</text></comment>',
    );
  }
  final names = <String>[
    for (final name in authors.keys) '<author>${escapeXml(name)}</author>',
  ];
  return '<comments xmlns="$spreadsheetNamespace">'
      '<authors>${names.join()}</authors>'
      '<commentList>$list</commentList></comments>';
}

// Excel numbers shapes in blocks of this many, a block belonging to one sheet.
const int _shapesPerBlock = 1024;

/// How many blocks of shape numbers [comments] comments take.
int shapeBlocks(int comments) =>
    comments == 0 ? 0 : comments ~/ _shapesPerBlock + 1;

/// The drawing Excel needs to show the boxes of [comments]. [firstBlock],
/// from 1, is the first block of shape numbers free for this sheet.
String commentShapesVml(List<XlsxComment> comments, int firstBlock) {
  final blocks = <int>[
    for (var i = 0; i < shapeBlocks(comments.length); i++) firstBlock + i,
  ];
  final firstShape = firstBlock * _shapesPerBlock + 1;
  final out = StringBuffer(
    '<xml xmlns:v="urn:schemas-microsoft-com:vml" '
    'xmlns:o="urn:schemas-microsoft-com:office:office" '
    'xmlns:x="urn:schemas-microsoft-com:office:excel">'
    '<o:shapelayout v:ext="edit">'
    '<o:idmap v:ext="edit" data="${blocks.join(',')}"/></o:shapelayout>'
    '<v:shapetype id="_x0000_t202" coordsize="21600,21600" o:spt="202" '
    'path="m,l,21600r21600,l21600,xe"><v:stroke joinstyle="miter"/>'
    '<v:path gradientshapeok="t" o:connecttype="rect"/></v:shapetype>',
  );
  for (var i = 0; i < comments.length; i++) {
    final cell = cellOf(comments[i].cell, 'comments');
    out.write(
      '<v:shape id="_x0000_s${firstShape + i}" type="#_x0000_t202" '
      'style="position:absolute;width:144pt;height:72pt;z-index:${i + 1};'
      'visibility:hidden" fillcolor="#ffffe1" o:insetmode="auto">'
      '<v:fill color2="#ffffe1"/>'
      '<v:shadow on="t" color="black" obscured="t"/>'
      '<v:path o:connecttype="none"/><v:textbox/>'
      '<x:ClientData ObjectType="Note"><x:MoveWithCells/>'
      '<x:SizeWithCells/><x:AutoFill>False</x:AutoFill>'
      '<x:Row>${cell.row}</x:Row><x:Column>${cell.column}</x:Column>'
      '</x:ClientData></v:shape>',
    );
  }
  out.write('</xml>');
  return out.toString();
}
