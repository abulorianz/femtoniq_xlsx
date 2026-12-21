import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show Deflate, getCrc32;

/// A zip of [parts], each stored or deflated, with full control over what
/// the directory claims, so broken and hostile files can be built.
Uint8List zipOf(
  Map<String, List<int>> parts, {
  bool deflate = true,
  int? method,
  int flags = 0,
  int Function(String name, int crc)? crcOf,
  int Function(String name, int size)? sizeOf,
}) {
  final out = BytesBuilder();
  final directory = BytesBuilder();
  var count = 0;
  for (final MapEntry(key: name, value: content) in parts.entries) {
    final nameBytes = utf8.encode(name);
    final packed = deflate ? Deflate(content).getBytes() : content;
    final entryMethod = method ?? (deflate ? 8 : 0);
    final crc = crcOf?.call(name, getCrc32(content)) ?? getCrc32(content);
    final size = sizeOf?.call(name, content.length) ?? content.length;
    final offset = out.length;
    out
      ..add(
        _le(<(int, int)>[
          (4, 0x04034b50),
          (2, 20),
          (2, flags),
          (2, entryMethod),
          (2, 0),
          (2, 0),
          (4, crc),
          (4, packed.length),
          (4, size),
          (2, nameBytes.length),
          (2, 0),
        ]),
      )
      ..add(nameBytes)
      ..add(packed);
    directory
      ..add(
        _le(<(int, int)>[
          (4, 0x02014b50),
          (2, 20),
          (2, 20),
          (2, flags),
          (2, entryMethod),
          (2, 0),
          (2, 0),
          (4, crc),
          (4, packed.length),
          (4, size),
          (2, nameBytes.length),
          (2, 0),
          (2, 0),
          (2, 0),
          (2, 0),
          (4, 0),
          (4, offset),
        ]),
      )
      ..add(nameBytes);
    count++;
  }
  final directoryOffset = out.length;
  final directoryBytes = directory.takeBytes();
  out
    ..add(directoryBytes)
    ..add(
      _le(<(int, int)>[
        (4, 0x06054b50),
        (2, 0),
        (2, 0),
        (2, count),
        (2, count),
        (4, directoryBytes.length),
        (4, directoryOffset),
        (2, 0),
      ]),
    );
  return out.takeBytes();
}

Uint8List _le(List<(int, int)> fields) {
  final data = ByteData(fields.fold(0, (sum, field) => sum + field.$1));
  var at = 0;
  for (final (width, value) in fields) {
    if (width == 2) {
      data.setUint16(at, value, Endian.little);
    } else {
      data.setUint32(at, value, Endian.little);
    }
    at += width;
  }
  return data.buffer.asUint8List();
}

const String _relsType =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

/// The parts of a small workbook whose first sheet holds [sheetData], the
/// inside of `<sheetData>`. [extra] adds or replaces parts.
Map<String, List<int>> workbookParts(
  String sheetData, {
  String? sharedStrings,
  String? styles,
  String workbookPr = '',
  Map<String, String> extra = const <String, String>{},
}) {
  final parts = <String, String>{
    '_rels/.rels':
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$_relsType/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
    'xl/workbook.xml':
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="$_relsType">$workbookPr'
        '<sheets><sheet name="Data" sheetId="1" r:id="rId1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$_relsType/worksheet" Target="worksheets/sheet1.xml"/>'
        '${sharedStrings == null ? '' : '<Relationship Id="rId2" Type="$_relsType/sharedStrings" Target="sharedStrings.xml"/>'}'
        '${styles == null ? '' : '<Relationship Id="rId3" Type="$_relsType/styles" Target="styles.xml"/>'}'
        '</Relationships>',
    'xl/worksheets/sheet1.xml':
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<sheetData>$sheetData</sheetData></worksheet>',
    if (sharedStrings != null)
      'xl/sharedStrings.xml':
          '<?xml version="1.0" encoding="UTF-8"?>'
          '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
          '$sharedStrings</sst>',
    if (styles != null)
      'xl/styles.xml':
          '<?xml version="1.0" encoding="UTF-8"?>'
          '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
          '$styles</styleSheet>',
    ...extra,
  };
  return <String, List<int>>{
    for (final MapEntry(:key, :value) in parts.entries) key: utf8.encode(value),
  };
}
