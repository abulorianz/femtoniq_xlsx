import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

/// The first sheet and the style sheet of a workbook holding one [cell].
(String, String) _encode(XlsxCell cell) {
  final bytes = encodeXlsx(<XlsxSheet>[
    XlsxSheet(
      name: 'a',
      rows: <List<XlsxCell?>>[
        <XlsxCell?>[cell],
      ],
    ),
  ]);
  final parts = <String, String>{
    for (final file in ZipDecoder().decodeBytes(bytes))
      file.name: utf8.decode(file.content as List<int>),
  };
  return (parts['xl/worksheets/sheet1.xml']!, parts['xl/styles.xml']!);
}

String _sheet(XlsxCell cell) => _encode(cell).$1;

void main() {
  test('a date is Excel\'s day number with a date format', () {
    final (sheet, styles) = _encode(XlsxDate(DateTime(2024, 1, 1)));
    expect(sheet, contains('<v>45292</v>'));
    expect(styles, contains('formatCode="yyyy-mm-dd"'));
  });

  test('a date ignores the time of day, also in UTC', () {
    expect(
      _sheet(XlsxDate(DateTime(2024, 1, 1, 23, 59))),
      contains('<v>45292</v>'),
    );
    expect(
      _sheet(XlsxDate(DateTime.utc(2024, 1, 1))),
      contains('<v>45292</v>'),
    );
  });

  test('a date-time adds the fraction of the day as the clock reads', () {
    final (sheet, styles) = _encode(XlsxDateTime(DateTime(2024, 1, 1, 18)));
    expect(sheet, contains('<v>45292.75</v>'));
    expect(styles, contains('formatCode="yyyy-mm-dd hh:mm"'));
    expect(
      _sheet(XlsxDateTime(DateTime.utc(2024, 1, 1, 6))),
      contains('<v>45292.25</v>'),
    );
    expect(
      _sheet(XlsxDateTime(DateTime(2024, 1, 1))),
      contains('<v>45292</v>'),
    );
  });

  test('the first and last days Excel holds correctly are numbers', () {
    expect(_sheet(XlsxDate(DateTime(1900, 3, 1))), contains('<v>61</v>'));
    expect(
      _sheet(XlsxDate(DateTime(9999, 12, 31))),
      contains('<v>2958465</v>'),
    );
  });

  test('a day outside that range is written as ISO text', () {
    final early = _sheet(XlsxDate(DateTime(1900, 2, 28)));
    expect(early, contains('t="inlineStr"'));
    expect(early, contains('>1900-02-28</t>'));
    expect(
      _sheet(XlsxDate(DateTime(10000, 1, 1))),
      contains('>10000-01-01</t>'),
    );
    expect(
      _sheet(XlsxDateTime(DateTime(1850, 5, 6, 7, 8))),
      contains('>1850-05-06 07:08</t>'),
    );
    expect(
      _sheet(XlsxDateTime(DateTime(1850, 5, 6, 7, 8, 9, 10))),
      contains('>1850-05-06 07:08:09.010</t>'),
    );
  });

  test('a style changes how a date is shown, not its value', () {
    final (sheet, styles) = _encode(
      XlsxDate(
        DateTime(2024, 1, 1),
        style: const XlsxStyle(format: XlsxFormat.custom('dd/mm/yyyy')),
      ),
    );
    expect(sheet, contains('<v>45292</v>'));
    expect(styles, contains('formatCode="dd/mm/yyyy"'));
    expect(styles, isNot(contains('yyyy-mm-dd')));
  });

  test('the text format stores a date as ISO text', () {
    final sheet = _sheet(
      XlsxDate(
        DateTime(2024, 1, 1),
        style: const XlsxStyle(format: XlsxFormat.text),
      ),
    );
    expect(sheet, contains('>2024-01-01</t>'));
  });
}
