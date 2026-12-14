import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('a filter is set on the sheet and named in the workbook', () {
    final parts = partsOf(const <XlsxSheet>[
      XlsxSheet(name: 'plain', rows: <List<XlsxCell?>>[]),
      XlsxSheet(
        name: "Ali's & co",
        rows: <List<XlsxCell?>>[],
        filter: XlsxRange('A1:C9'),
      ),
    ]);
    expect(
      parts['xl/worksheets/sheet2.xml'],
      contains('<autoFilter ref="A1:C9"/>'),
    );
    expect(
      parts['xl/workbook.xml'],
      contains(
        '<definedName name="_xlnm._FilterDatabase" localSheetId="1" '
        "hidden=\"1\">'Ali''s &amp; co'!\$A\$1:\$C\$9</definedName>",
      ),
    );
    expect(parts['xl/worksheets/sheet1.xml'], isNot(contains('autoFilter')));
  });

  test('a filter that is not a range is refused', () {
    expect(
      () => worksheetOf(
        const XlsxSheet(
          name: 'a',
          rows: <List<XlsxCell?>>[],
          filter: XlsxRange('A:C'),
        ),
      ),
      throwsArgumentError,
    );
  });
}
