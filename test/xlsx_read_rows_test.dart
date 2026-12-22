import 'dart:convert';
import 'dart:typed_data';

import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';
import 'package:femtoniq_xlsx/src/read/xlsx_read_result.dart';
import 'package:femtoniq_xlsx/src/read/xlsx_xml_reader.dart';
import 'package:test/test.dart';

import 'read_helpers.dart';

/// The rows read, failing the test on an [XlsxRowsFailed].
List<XlsxRow> _rows(Iterable<XlsxRowResult> results) => <XlsxRow>[
  for (final item in results)
    switch (item) {
      XlsxRowRead(:final row) => row,
      XlsxRowsFailed() => fail('expected rows, got $item'),
    },
];

/// The rows before the failure, and the failure itself.
(List<XlsxRow>, XlsxRowsFailed) _failed(Iterable<XlsxRowResult> results) {
  final rows = <XlsxRow>[];
  for (final item in results) {
    switch (item) {
      case XlsxRowRead(:final row):
        rows.add(row);
      case XlsxRowsFailed():
        return (rows, item);
    }
  }
  fail('expected a failure, got ${rows.length} rows');
}

/// Every event of [reader], with its name, text and attributes.
List<String> _events(XlsxXmlReader reader) {
  final events = <String>[];
  while (true) {
    final event = reader.next();
    switch (event) {
      case XmlEvent.done:
        return events;
      case XmlEvent.start:
        events.add(
          'start ${reader.name} ${reader.attribute('r')} '
          '${reader.attribute('t')} ${reader.isEmpty}',
        );
      case XmlEvent.end:
        events.add('end ${reader.name}');
      case XmlEvent.text:
        events.add('text ${reader.text}');
    }
  }
}

/// [bytes] given [size] bytes at a time.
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

/// A sheet of [count] rows, with repeated text so that deflate refers back
/// a long way, across many blocks.
Uint8List _bigWorkbook(int count) => encodeXlsx(<XlsxSheet>[
  XlsxSheet(
    name: 'Big',
    rows: <List<XlsxCell?>>[
      for (var i = 0; i < count; i++)
        <XlsxCell?>[
          XlsxNumber('$i'),
          XlsxText('customer ${i % 97} — عميل ${i % 13}'),
          null,
          XlsxNumber('${i * 3}.25'),
        ],
    ],
  ),
]);

void main() {
  group('readXlsxRows', () {
    test('gives each row with values, with its index, top to bottom', () {
      final bytes = zipOf(
        workbookParts(
          '<row r="1"><c r="A1" t="inlineStr"><is><t>a</t></is></c></row>'
          '<row r="2"><c r="A2" s="0"/></row>'
          '<row r="4"><c r="C4"><v>1.5</v></c></row>',
        ),
      );
      final rows = _rows(readXlsxRows(bytes));
      expect(rows.map((r) => r.index), <int>[0, 3]);
      expect(rows[0].cells, const <XlsxValue?>[XlsxTextValue('a')]);
      expect(rows[1].cells, const <XlsxValue?>[
        null,
        null,
        XlsxNumberValue('1.5', ''),
      ]);
      expect(rows[1].valueAt(2), const XlsxNumberValue('1.5', ''));
      expect(rows[1].valueAt(7), isNull);
    });

    test('reads every row of a sheet unpacked in many pieces', () {
      final bytes = _bigWorkbook(20000);
      final rows = _rows(readXlsxRows(bytes, name: 'Big'));
      expect(rows, hasLength(20000));
      for (var i = 0; i < rows.length; i++) {
        expect(rows[i].index, i);
        expect(rows[i].cells, <XlsxValue?>[
          XlsxNumberValue('$i', ''),
          XlsxTextValue('customer ${i % 97} — عميل ${i % 13}'),
          null,
          XlsxNumberValue('${i * 3}.25', ''),
        ]);
      }
      final sheet = switch (decodeXlsxSheet(bytes)) {
        XlsxReadSuccess(:final value) => value,
        XlsxReadFailure() => fail('decode failed'),
      };
      expect(sheet.rows, hasLength(20000));
      expect(sheet.rows.last, rows.last.cells);
    });

    test('reads a sheet stored without compression', () {
      final bytes = zipOf(
        workbookParts('<row><c><v>7</v></c></row>'),
        deflate: false,
      );
      expect(_rows(readXlsxRows(bytes)).single.cells, const <XlsxValue?>[
        XlsxNumberValue('7', ''),
      ]);
    });

    test('each pass reads the file again', () {
      final rows = readXlsxRows(
        zipOf(workbookParts('<row><c><v>1</v></c></row>')),
      );
      expect(_rows(rows), hasLength(1));
      expect(_rows(rows), hasLength(1));
    });

    test('wrong arguments throw at once, before any reading', () {
      final bytes = Uint8List(0);
      expect(
        () => readXlsxRows(bytes, index: 0, name: 'a'),
        throwsArgumentError,
      );
      expect(() => readXlsxRows(bytes, index: -1), throwsArgumentError);
      expect(
        () => readXlsxRows(bytes, limits: const XlsxReadLimits(maxRows: 0)),
        throwsArgumentError,
      );
    });

    test('a file that cannot be opened gives one failure', () {
      final (rows, failure) = _failed(readXlsxRows(utf8.encode('a,b')));
      expect(rows, isEmpty);
      expect(failure.error, XlsxReadError.notXlsx);

      final (_, missing) = _failed(
        readXlsxRows(zipOf(workbookParts('')), name: 'Nope'),
      );
      expect(missing.error, XlsxReadError.sheetNotFound);
    });

    test('the rows before broken XML come first, the failure last', () {
      final bytes = zipOf(
        workbookParts(
          '<row r="1"><c r="A1"><v>1</v></c></row>'
          '<row r="2"><c r="A2"><v>2</v></c></row>'
          '<row r="3"><c r="A3"><v>3</v>',
        ),
      );
      final (rows, failure) = _failed(readXlsxRows(bytes));
      expect(rows.map((r) => r.index), <int>[0, 1]);
      expect(failure.error, XlsxReadError.damaged);
    });

    test('a row past the limit stops the reading there', () {
      final bytes = zipOf(
        workbookParts(
          '<row r="1"><c r="A1"><v>1</v></c></row>'
          '<row r="3"><c r="A3"><v>3</v></c></row>',
        ),
      );
      final (rows, failure) = _failed(
        readXlsxRows(bytes, limits: const XlsxReadLimits(maxRows: 2)),
      );
      expect(rows.map((r) => r.index), <int>[0]);
      expect(failure.error, XlsxReadError.tooManyRows);
    });

    test('a checksum that does not match fails at the end of the sheet', () {
      final bytes = zipOf(
        workbookParts('<row><c><v>1</v></c></row>'),
        crcOf: (name, crc) => name.endsWith('sheet1.xml') ? crc ^ 1 : crc,
      );
      final (_, failure) = _failed(readXlsxRows(bytes));
      expect(failure.error, XlsxReadError.damaged);
    });

    test('a part that unpacks far past its stated size stops at the ratio, '
        'before it fills the memory', () {
      final parts = workbookParts('')
        ..['xl/worksheets/sheet1.xml'] = <int>[
          ...utf8.encode('<worksheet><sheetData>'),
          ...List<int>.filled(30 * 1024 * 1024, 0x20),
          ...utf8.encode('</sheetData></worksheet>'),
        ];
      final bytes = zipOf(
        parts,
        sizeOf: (name, size) => name.endsWith('sheet1.xml') ? 100 : size,
      );
      final (_, failure) = _failed(readXlsxRows(bytes));
      expect(failure.error, XlsxReadError.tooLarge);
    });

    test('a row split in two places by the file is merged by '
        'decodeXlsxSheet', () {
      final bytes = zipOf(
        workbookParts(
          '<row r="1"><c r="A1"><v>1</v></c></row>'
          '<row r="2"><c r="A2"><v>2</v></c></row>'
          '<row r="1"><c r="C1"><v>3</v></c></row>',
        ),
      );
      expect(_rows(readXlsxRows(bytes)).map((r) => r.index), <int>[0, 1, 0]);
      final sheet = switch (decodeXlsxSheet(bytes)) {
        XlsxReadSuccess(:final value) => value,
        XlsxReadFailure() => fail('decode failed'),
      };
      expect(sheet.rows[0], const <XlsxValue?>[
        XlsxNumberValue('1', ''),
        null,
        XlsxNumberValue('3', ''),
      ]);
    });
  });

  group('the XML reader, a piece at a time', () {
    final xml = Uint8List.fromList(
      utf8.encode(
        '\uFEFF<?xml version="1.0"?><!-- a > comment -->'
        '<worksheet a="x>y" b=\'q"\'><sheetData>'
        '<row r="1"><c r="A1" t="s"><v>12</v></c>'
        '<c r="B1" t="inlineStr"><is><t xml:space="preserve"> مرحبا &amp; 😀 </t>'
        '</is></c><c r="C1"/></row>'
        '<row r="2"><c r="A2" t="str"><v><![CDATA[a<b]]></v></c></row>'
        '</sheetData></worksheet>',
      ),
    );

    test('gives the same events for every piece size', () {
      final whole = _events(XlsxXmlReader(xml, 'sheet'));
      expect(whole, contains('text  مرحبا & 😀 '));
      expect(whole, contains('text a<b'));
      for (final size in <int>[1, 2, 3, 5, 7, 64, xml.length]) {
        expect(
          _events(XlsxXmlReader.pieces(_piecesOf(xml, size), 'sheet')),
          whole,
          reason: 'pieces of $size',
        );
      }
    });

    test('XML cut short in a piece still fails', () {
      final cut = Uint8List.sublistView(xml, 0, xml.length - 10);
      expect(
        () => _events(XlsxXmlReader.pieces(_piecesOf(cut, 3), 'sheet')),
        throwsA(
          isA<ReadFailure>().having(
            (f) => f.error,
            'error',
            XlsxReadError.damaged,
          ),
        ),
      );
    });
  });
}
