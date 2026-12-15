import 'dart:typed_data' show Uint8List;

import 'xlsx_range.dart';

// Office measures in English Metric Units; this many make a pixel.
const int _emuPerPixel = 9525;
const int _maxSide = 10000;

/// The file extension of the picture in [bytes]. Throws [ArgumentError] when
/// it is neither PNG nor JPEG.
String imageExtension(Uint8List bytes) {
  bool startsWith(List<int> magic) {
    if (bytes.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) return false;
    }
    return true;
  }

  if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return 'png';
  }
  if (startsWith(const [0xFF, 0xD8, 0xFF])) return 'jpeg';
  throw ArgumentError.value(bytes.length, 'bytes', 'not a PNG or JPEG file');
}

/// The anchor of the picture related as [relation]; [id] numbers it within
/// the drawing.
String pictureAnchorXml(
  String cell,
  int width,
  int height,
  int id,
  String relation,
) => _anchor(
  cell,
  width,
  height,
  'images',
  '<xdr:pic><xdr:nvPicPr><xdr:cNvPr id="$id" name="Picture $id"/>'
      '<xdr:cNvPicPr/></xdr:nvPicPr>'
      '<xdr:blipFill><a:blip r:embed="$relation"/>'
      '<a:stretch><a:fillRect/></a:stretch></xdr:blipFill>'
      '<xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr>'
      '</xdr:pic>',
);

/// The anchor of the chart related as [relation].
String chartAnchorXml(
  String cell,
  int width,
  int height,
  int id,
  String relation,
) => _anchor(
  cell,
  width,
  height,
  'charts',
  '<xdr:graphicFrame macro=""><xdr:nvGraphicFramePr>'
      '<xdr:cNvPr id="$id" name="Chart $id"/><xdr:cNvGraphicFramePr/>'
      '</xdr:nvGraphicFramePr>'
      '<xdr:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/></xdr:xfrm>'
      '<a:graphic><a:graphicData '
      'uri="http://schemas.openxmlformats.org/drawingml/2006/chart">'
      '<c:chart '
      'xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart" '
      'r:id="$relation"/></a:graphicData></a:graphic></xdr:graphicFrame>',
);

/// The `drawingN.xml` part holding [anchors].
String drawingXml(String anchors, String relationsNamespace) =>
    '<xdr:wsDr xmlns:xdr='
    '"http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" '
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
    'xmlns:r="$relationsNamespace">$anchors</xdr:wsDr>';

String _anchor(
  String cell,
  int width,
  int height,
  String argument,
  String content,
) {
  final at = cellOf(cell, argument);
  for (final side in <int>[width, height]) {
    if (side < 1 || side > _maxSide) {
      throw ArgumentError.value(side, argument, 'not 1 to $_maxSide pixels');
    }
  }
  return '<xdr:oneCellAnchor><xdr:from>'
      '<xdr:col>${at.column}</xdr:col><xdr:colOff>0</xdr:colOff>'
      '<xdr:row>${at.row}</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from>'
      '<xdr:ext cx="${width * _emuPerPixel}" cy="${height * _emuPerPixel}"/>'
      '$content<xdr:clientData/></xdr:oneCellAnchor>';
}
