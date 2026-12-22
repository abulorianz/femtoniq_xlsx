import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';
import 'package:test/test.dart';

import 'read_helpers.dart';

XlsxCellSheet _cells(XlsxReadResult<XlsxCellSheet> result) => switch (result) {
  XlsxReadSuccess(:final value) => value,
  XlsxReadFailure() => fail('expected cells, got $result'),
};

const XlsxStyle _bold = XlsxStyle(font: XlsxFont(bold: true));
const XlsxStyle _filled = XlsxStyle(fill: XlsxColor(0xFFE8A3));

void main() {
  group('decodeXlsxCells', () {
    final bytes = encodeXlsx(<XlsxSheet>[
      XlsxSheet(
        name: 'Data',
        rows: <List<XlsxCell?>>[
          const <XlsxCell?>[XlsxText('Name', style: _bold), XlsxText('plain')],
          <XlsxCell?>[
            XlsxNumber('12.5'),
            null,
            XlsxNumber('3', style: _filled),
          ],
          const <XlsxCell?>[],
          const <XlsxCell?>[XlsxText('', style: _filled)],
        ],
      ),
    ]);

    test('gives each cell its value and its style', () {
      final sheet = _cells(decodeXlsxCells(bytes));
      expect(sheet.name, 'Data');
      expect(
        sheet.cellAt(0, 0),
        const XlsxReadCell(value: XlsxTextValue('Name'), style: _bold),
      );
      expect(
        sheet.cellAt(0, 1),
        const XlsxReadCell(value: XlsxTextValue('plain')),
      );
      // The writer gives a number without a style a format that keeps its
      // decimals, and the file says so.
      expect(
        sheet.cellAt(1, 0),
        const XlsxReadCell(
          value: XlsxNumberValue('12.5', ''),
          style: XlsxStyle(format: XlsxFormat.custom('#,##0.0')),
        ),
      );
      expect(sheet.cellAt(1, 1), isNull);
      expect(
        sheet.cellAt(1, 2),
        const XlsxReadCell(
          value: XlsxNumberValue('3', ''),
          style: XlsxStyle(
            fill: XlsxColor(0xFFE8A3),
            format: XlsxFormat.custom('#,##0'),
          ),
        ),
      );
      expect(sheet.rows[2], isEmpty);
    });

    test('matches decodeXlsxSheet and readXlsxSheetDetails', () {
      final values = switch (decodeXlsxSheet(bytes)) {
        XlsxReadSuccess(:final value) => value,
        XlsxReadFailure() => fail('decode failed'),
      };
      final details = switch (readXlsxSheetDetails(bytes)) {
        XlsxReadSuccess(:final value) => value,
        XlsxReadFailure() => fail('details failed'),
      };
      final sheet = _cells(decodeXlsxCells(bytes));
      for (var row = 0; row < 5; row++) {
        for (var column = 0; column < 4; column++) {
          final cell = sheet.cellAt(row, column);
          expect(cell?.value, values.valueAt(row, column));
          expect(cell?.style, details.styleAt(row, column));
        }
      }
    });

    test('a cell with a style and no value is kept', () {
      final parts = workbookParts(
        '<row r="1"><c r="B1" s="1"/></row>',
        styles:
            '<fonts count="2"><font/><font><b/></font></fonts>'
            '<cellXfs count="2"><xf/><xf fontId="1"/></cellXfs>',
      );
      final sheet = _cells(decodeXlsxCells(zipOf(parts)));
      expect(sheet.rows, hasLength(1));
      expect(sheet.cellAt(0, 0), isNull);
      expect(
        sheet.cellAt(0, 1),
        const XlsxReadCell(style: XlsxStyle(font: XlsxFont(bold: true))),
      );
      // The values alone know nothing of it.
      final values = switch (decodeXlsxSheet(zipOf(parts))) {
        XlsxReadSuccess(:final value) => value,
        XlsxReadFailure() => fail('decode failed'),
      };
      expect(values.rows, isEmpty);
    });

    test('limits and wrong arguments, as decodeXlsxSheet', () {
      expect(switch (decodeXlsxCells(
        bytes,
        limits: const XlsxReadLimits(maxRows: 2),
      )) {
        XlsxReadSuccess() => null,
        XlsxReadFailure(:final error) => error,
      }, XlsxReadError.tooManyRows);
      expect(
        () => decodeXlsxCells(bytes, index: 0, name: 'Data'),
        throwsArgumentError,
      );
    });
  });
}
