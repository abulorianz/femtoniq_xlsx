import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

import 'helpers.dart';

String _sheet({int rows = 0, int columns = 0}) => worksheetOf(
  XlsxSheet(
    name: 'a',
    rows: const <List<XlsxCell?>>[],
    freezeRows: rows,
    freezeColumns: columns,
  ),
);

void main() {
  test('frozen rows, columns or both get the matching pane', () {
    expect(
      _sheet(rows: 2),
      contains(
        '<pane ySplit="2" topLeftCell="A3" activePane="bottomLeft" '
        'state="frozen"/>',
      ),
    );
    expect(
      _sheet(columns: 1),
      contains(
        '<pane xSplit="1" topLeftCell="B1" activePane="topRight" '
        'state="frozen"/>',
      ),
    );
    expect(
      _sheet(rows: 1, columns: 1),
      contains('topLeftCell="B2" activePane="bottomRight"'),
    );
    expect(_sheet(), isNot(contains('<pane')));
  });

  test('a count outside the sheet is refused', () {
    expect(() => _sheet(rows: -1), throwsArgumentError);
    expect(() => _sheet(rows: 1048576), throwsArgumentError);
    expect(() => _sheet(columns: 16384), throwsArgumentError);
  });
}
