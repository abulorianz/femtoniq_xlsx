import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

import 'helpers.dart';

XlsxSheet _sheet(XlsxPrintSetup? setup) =>
    XlsxSheet(name: 'a', rows: const <List<XlsxCell?>>[], printSetup: setup);

void main() {
  test('paper, orientation, fit and repeated rows are written', () {
    final parts = partsOf(<XlsxSheet>[
      _sheet(
        const XlsxPrintSetup(
          paper: XlsxPaper.a4,
          landscape: true,
          fitToWidth: true,
          repeatRows: 2,
          margins: XlsxMargins(left: 1, right: 0),
        ),
      ),
    ]);
    final sheet = parts['xl/worksheets/sheet1.xml']!;
    expect(sheet, contains('<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>'));
    expect(sheet, contains('<pageMargins left="1" right="0" top="0.75"'));
    expect(
      sheet,
      contains(
        '<pageSetup paperSize="9" orientation="landscape" fitToWidth="1" '
        'fitToHeight="0"/></worksheet>',
      ),
    );
    expect(
      parts['xl/workbook.xml'],
      contains(
        '<definedName name="_xlnm.Print_Titles" localSheetId="0">'
        "'a'!\$1:\$2</definedName>",
      ),
    );
  });

  test('a sheet without a setup has no page elements', () {
    final xml = worksheetOf(_sheet(null));
    expect(xml, isNot(contains('page')));
  });

  test('values Excel cannot hold are refused', () {
    for (final setup in const <XlsxPrintSetup>[
      XlsxPrintSetup(repeatRows: -1),
      XlsxPrintSetup(margins: XlsxMargins(top: -1)),
      XlsxPrintSetup(margins: XlsxMargins(top: double.nan)),
    ]) {
      expect(() => worksheetOf(_sheet(setup)), throwsArgumentError);
    }
  });
}
