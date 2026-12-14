import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

import 'helpers.dart';

XlsxSheet _sheet(List<String> merges, {List<List<XlsxCell?>>? rows}) =>
    XlsxSheet(
      name: 'a',
      merges: <XlsxRange>[for (final range in merges) XlsxRange(range)],
      rows:
          rows ??
          const <List<XlsxCell?>>[
            <XlsxCell?>[XlsxText('title')],
          ],
    );

void main() {
  test('merged ranges are listed after the rows', () {
    final xml = worksheetOf(_sheet(<String>['A1:C1', 'A2:A3']));
    expect(
      xml,
      contains(
        '</sheetData><mergeCells count="2"><mergeCell ref="A1:C1"/>'
        '<mergeCell ref="A2:A3"/></mergeCells>',
      ),
    );
    expect(xml, isNot(contains('r="B1"')));
  });

  test('the style of the first cell covers the whole merge', () {
    final xml = worksheetOf(
      _sheet(
        <String>['A1:B2'],
        rows: const <List<XlsxCell?>>[
          <XlsxCell?>[
            XlsxText('x', style: XlsxStyle(fill: XlsxColor(0xFF0000))),
          ],
        ],
      ),
    );
    for (final cell in <String>['B1', 'A2', 'B2']) {
      expect(xml, contains('<c r="$cell" s="1"/>'));
    }
  });

  test('what Excel would refuse or discard is refused', () {
    for (final merges in <List<String>>[
      <String>['A1'],
      <String>['A1:A1'],
      <String>['B1:A1'],
      <String>['a1:b1'],
      <String>['A0:B1'],
      <String>['A1:XFE1'],
      <String>['A1:B1048577'],
      <String>['A1:B2', 'B2:C3'],
      <String>['A1:XFD1048576'],
    ]) {
      expect(
        () => worksheetOf(_sheet(merges)),
        throwsArgumentError,
        reason: '$merges',
      );
    }
    expect(
      () => worksheetOf(
        _sheet(
          <String>['A1:B1'],
          rows: const <List<XlsxCell?>>[
            <XlsxCell?>[XlsxText('a'), XlsxText('lost')],
          ],
        ),
      ),
      throwsArgumentError,
    );
  });

  test('the last column and row are accepted', () {
    expect(
      worksheetOf(_sheet(<String>['XFC1048576:XFD1048576'])),
      contains('ref="XFC1048576:XFD1048576"'),
    );
  });
}
