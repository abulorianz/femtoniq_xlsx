import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// The width written for each column number, counted from 1.
Map<int, int> _widths(XlsxSheet sheet) => <int, int>{
  for (final match in RegExp(
    r'<col min="([0-9]+)" max="[0-9]+" width="([0-9]+)"',
  ).allMatches(worksheetOf(sheet)))
    int.parse(match.group(1)!): int.parse(match.group(2)!),
};

void main() {
  test('each column is as wide as its longest content', () {
    final widths = _widths(
      XlsxSheet(
        name: 'a',
        autoWidth: true,
        rows: <List<XlsxCell?>>[
          <XlsxCell?>[
            const XlsxText('ab'),
            XlsxNumber('1234567'),
            XlsxDate(DateTime(2024)),
            null,
            const XlsxFormula('A1'),
          ],
          const <XlsxCell?>[XlsxText('first line\nx')],
        ],
      ),
    );
    expect(widths, <int, int>{1: 12, 2: 11, 3: 12});
  });

  test('a given width wins and a merged title widens nothing', () {
    final widths = _widths(
      const XlsxSheet(
        name: 'a',
        autoWidth: true,
        columnWidths: <int>[7],
        merges: <XlsxRange>[XlsxRange('B1:C1')],
        rows: <List<XlsxCell?>>[
          <XlsxCell?>[
            XlsxText('a much longer text'),
            XlsxText('a title across columns'),
          ],
          <XlsxCell?>[null, XlsxText('abc'), XlsxText('a')],
        ],
      ),
    );
    expect(widths, <int, int>{1: 7, 2: 5, 3: 3});
  });

  test('a width never passes 255, and none is written when off', () {
    final rows = <List<XlsxCell?>>[
      <XlsxCell?>[XlsxText('x' * 1000)],
    ];
    expect(
      _widths(XlsxSheet(name: 'a', autoWidth: true, rows: rows)),
      <int, int>{1: 255},
    );
    expect(_widths(XlsxSheet(name: 'a', rows: rows)), isEmpty);
  });
}
