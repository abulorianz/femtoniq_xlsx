import 'dart:convert';
import 'dart:typed_data';

import 'package:femtoniq_xlsx/src/read/xlsx_xml_reader.dart';
import 'package:test/test.dart';

/// The text of every text event, and the `v` attribute of every start.
List<String> _read(XlsxXmlReader reader) {
  final found = <String>[];
  while (true) {
    switch (reader.next()) {
      case XmlEvent.done:
        return found;
      case XmlEvent.start:
        final value = reader.attribute('v');
        if (value != null) found.add('attribute $value');
      case XmlEvent.text:
        found.add('text ${reader.text}');
      case XmlEvent.end:
        break;
    }
  }
}

Uint8List? Function() _piecesOf(Uint8List bytes, int size) {
  var at = 0;
  return () {
    if (at >= bytes.length) return null;
    final stop = at + size > bytes.length ? bytes.length : at + size;
    final piece = Uint8List.sublistView(bytes, at, stop);
    at = stop;
    return piece;
  };
}

void main() {
  // XML 1.0, sections 2.11 and 3.3.3: Excel on Windows writes CR LF inside
  // cell text.
  final xml = Uint8List.fromList(
    utf8.encode(
      '<r><t>one\r\ntwo</t><t>lone\rcr</t><t>kept&#13;cr</t>'
      '<t><![CDATA[a\r\nb]]></t><a v="x\r\ny\tz&#10;w"/><t>plain</t></r>',
    ),
  );

  test('CR LF and a lone CR read as LF; a character reference is kept', () {
    expect(_read(XlsxXmlReader(xml, 'part')), <String>[
      'text one\ntwo',
      'text lone\ncr',
      'text kept\rcr',
      'text a\nb',
      'attribute x y z\nw',
      'text plain',
    ]);
  });

  test('the same for every piece size', () {
    final whole = _read(XlsxXmlReader(xml, 'part'));
    for (final size in <int>[1, 2, 3, 5, 7, xml.length]) {
      expect(
        _read(XlsxXmlReader.pieces(_piecesOf(xml, size), 'part')),
        whole,
        reason: 'pieces of $size',
      );
    }
  });
}
