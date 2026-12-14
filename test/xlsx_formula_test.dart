import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

import 'helpers.dart';

XlsxSheet _sheet(XlsxCell cell) => XlsxSheet(
  name: 'a',
  rows: <List<XlsxCell?>>[
    <XlsxCell?>[cell],
  ],
);

void main() {
  test('a formula is written escaped, with no stored result', () {
    final parts = partsOf(<XlsxSheet>[
      _sheet(const XlsxFormula('IF(B1<2,"a&b",_x0041_)')),
    ]);
    expect(
      parts['xl/worksheets/sheet1.xml'],
      contains('<c r="A1" s="0"><f>IF(B1&lt;2,"a&amp;b",_x0041_)</f></c>'),
    );
    expect(parts['xl/workbook.xml'], contains('<calcPr fullCalcOnLoad="1"/>'));
  });

  test('a workbook without formulas asks for no calculation', () {
    final parts = partsOf(<XlsxSheet>[_sheet(const XlsxText('=1+1'))]);
    expect(parts['xl/workbook.xml'], isNot(contains('calcPr')));
    expect(parts['xl/worksheets/sheet1.xml'], isNot(contains('<f>')));
  });

  test('a formula Excel would refuse is refused', () {
    for (final formula in <String>['', '=1+1', 'A' * 8193, 'A1\u0001']) {
      expect(
        () => worksheetOf(_sheet(XlsxFormula(formula))),
        throwsArgumentError,
      );
    }
  });
}
