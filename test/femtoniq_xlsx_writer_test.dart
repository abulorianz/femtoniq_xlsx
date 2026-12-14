import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:test/test.dart';
import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';

Map<String, String> _parts(List<XlsxSheet> sheets) => <String, String>{
  for (final file in ZipDecoder().decodeBytes(encodeXlsx(sheets)))
    file.name: utf8.decode(file.content as List<int>),
};

String _sheet(List<XlsxCell?> row, {bool rightToLeft = false}) =>
    _parts(<XlsxSheet>[
      XlsxSheet(
        name: 'a',
        rows: <List<XlsxCell?>>[row],
        rightToLeft: rightToLeft,
      ),
    ])['xl/worksheets/sheet1.xml']!;

void main() {
  test('holds the parts a workbook needs, one sheet file per sheet', () {
    final parts = _parts(const <XlsxSheet>[
      XlsxSheet(name: 'تقرير', rows: <List<XlsxCell?>>[]),
      XlsxSheet(name: 'b', rows: <List<XlsxCell?>>[]),
    ]);
    expect(parts.keys, <String>[
      '[Content_Types].xml',
      '_rels/.rels',
      'xl/workbook.xml',
      'xl/_rels/workbook.xml.rels',
      'xl/styles.xml',
      'xl/worksheets/sheet1.xml',
      'xl/worksheets/sheet2.xml',
    ]);
    expect(parts['xl/workbook.xml'], contains('<sheet name="تقرير"'));
  });

  test('a right-to-left sheet says so; a left-to-right one does not', () {
    expect(
      _sheet(const <XlsxCell?>[], rightToLeft: true),
      contains('rightToLeft="1"'),
    );
    expect(_sheet(const <XlsxCell?>[]), isNot(contains('rightToLeft')));
  });

  test('text is escaped and never a formula; an empty cell is skipped', () {
    final xml = _sheet(const <XlsxCell?>[
      XlsxText('=1+1 <&"> _x0041_\u0001'),
      null,
      XlsxText('c'),
    ]);
    expect(xml, contains('=1+1 &lt;&amp;&quot;&gt; _x005F_x0041_</t>'));
    expect(xml, isNot(contains('<f>')));
    expect(xml, isNot(contains('r="B1"')));
    expect(xml, contains('r="C1"'));
  });

  test('a number keeps its exact digits and gets its own decimals', () {
    final parts = _parts(<XlsxSheet>[
      XlsxSheet(
        name: 'a',
        rows: <List<XlsxCell?>>[
          <XlsxCell?>[XlsxNumber('-1250'), XlsxNumber('0.750')],
        ],
      ),
    ]);
    final sheet = parts['xl/worksheets/sheet1.xml']!;
    expect(sheet, contains('<v>-1250</v>'));
    expect(sheet, contains('<v>0.750</v>'));
    expect(parts['xl/styles.xml'], contains('formatCode="#,##0.000"'));
    expect(parts['xl/styles.xml'], contains('<xf numFmtId="3"'));
  });

  test('more digits than Excel holds are written as text', () {
    final xml = _sheet(<XlsxCell?>[XlsxNumber('1234567890123456')]);
    expect(xml, contains('t="inlineStr"'));
    expect(xml, contains('>1234567890123456</t>'));
  });

  test('what is not plain decimal text is not a number', () {
    for (final text in <String>['1,5', '1e3', ' 1', '01', 'NaN', '١']) {
      expect(() => XlsxNumber(text), throwsArgumentError, reason: text);
    }
  });

  test('column letters run past Z', () {
    final xml = _sheet(List<XlsxCell?>.filled(703, const XlsxText('x')));
    for (final cell in <String>['Z1', 'AA1', 'ZZ1', 'AAA1']) {
      expect(xml, contains('r="$cell"'));
    }
  });

  test('a name or a text Excel would refuse is refused, not cut', () {
    XlsxSheet named(String name) =>
        XlsxSheet(name: name, rows: const <List<XlsxCell?>>[]);
    for (final sheets in <List<XlsxSheet>>[
      <XlsxSheet>[],
      <XlsxSheet>[named('')],
      <XlsxSheet>[named('a/b')],
      <XlsxSheet>[named('x' * 32)],
      <XlsxSheet>[named('A'), named('a')],
    ]) {
      expect(() => encodeXlsx(sheets), throwsArgumentError);
    }
    expect(
      () => _sheet(<XlsxCell?>[XlsxText('x' * 32768)]),
      throwsArgumentError,
    );
  });

  test('a column width outside 0 to 255 is refused', () {
    XlsxSheet wide(List<int> widths) => XlsxSheet(
      name: 'a',
      rows: const <List<XlsxCell?>>[],
      columnWidths: widths,
    );
    for (final widths in <List<int>>[
      <int>[-1],
      <int>[256],
      List<int>.filled(16385, 10),
    ]) {
      expect(() => encodeXlsx(<XlsxSheet>[wide(widths)]), throwsArgumentError);
    }
    expect(
      () => encodeXlsx(<XlsxSheet>[
        wide(<int>[0, 255]),
      ]),
      returnsNormally,
    );
  });

  test('more decimals than Excel can show are written as text', () {
    final thirty = '0.${'0' * 29}1';
    final more = '0.${'0' * 30}1';
    expect(XlsxNumber(thirty).fitsExcel, isTrue);
    expect(XlsxNumber(more).fitsExcel, isFalse);
    final xml = _sheet(<XlsxCell?>[XlsxNumber(more)]);
    expect(xml, contains('t="inlineStr"'));
    expect(xml, contains('>$more</t>'));
  });

  test('the sheet name Excel reserves is refused in any case', () {
    for (final name in <String>['History', 'history', 'HISTORY']) {
      expect(
        () => encodeXlsx(<XlsxSheet>[
          XlsxSheet(name: name, rows: const <List<XlsxCell?>>[]),
        ]),
        throwsArgumentError,
        reason: name,
      );
    }
  });

  test('the same content gives the same bytes', () {
    const sheets = <XlsxSheet>[
      XlsxSheet(
        name: 'a',
        rows: <List<XlsxCell?>>[
          <XlsxCell?>[XlsxText('x')],
        ],
      ),
    ];
    expect(encodeXlsx(sheets), encodeXlsx(sheets));
  });
}
