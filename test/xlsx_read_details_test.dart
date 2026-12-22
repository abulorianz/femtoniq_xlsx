import 'dart:typed_data';

import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';
import 'package:test/test.dart';

import 'read_helpers.dart';

XlsxSheetDetails _details(XlsxReadResult<XlsxSheetDetails> result) =>
    switch (result) {
      XlsxReadSuccess(:final value) => value,
      XlsxReadFailure() => fail('expected details, got $result'),
    };

XlsxReadError _error(XlsxReadResult<XlsxSheetDetails> result) =>
    switch (result) {
      XlsxReadSuccess() => fail('expected a failure, got details'),
      XlsxReadFailure(:final error) => error,
    };

const XlsxStyle _title = XlsxStyle(
  font: XlsxFont(
    bold: true,
    size: 14,
    name: 'Arial',
    color: XlsxColor(0xFFFFFF),
  ),
  fill: XlsxColor(0x1B1F5E),
  align: XlsxAlign(horizontal: XlsxHorizontal.center, wrap: true),
);

const XlsxStyle _money = XlsxStyle(
  format: XlsxFormat.custom('#,##0.00 "IQD"'),
  border: XlsxBorder.all(XlsxLine.thin, color: XlsxColor(0x6C3CE1)),
  locked: false,
);

void main() {
  group('readXlsxSheetDetails', () {
    final bytes = encodeXlsx(<XlsxSheet>[
      const XlsxSheet(name: 'First', rows: <List<XlsxCell?>>[]),
      XlsxSheet(
        name: 'التقرير',
        rows: <List<XlsxCell?>>[
          const <XlsxCell?>[XlsxText('Title', style: _title)],
          <XlsxCell?>[
            const XlsxText('plain'),
            XlsxNumber('1250.5', style: _money),
          ],
          <XlsxCell?>[
            null,
            null,
            XlsxNumber(
              '0.25',
              style: const XlsxStyle(format: XlsxFormat.percent()),
            ),
          ],
        ],
        merges: const <XlsxRange>[XlsxRange('A1:C1')],
        comments: const <XlsxComment>[
          XlsxComment('B2', 'تحقق من المبلغ', author: 'Ali'),
          XlsxComment('A2', 'Second line\nhere'),
        ],
      ),
    ]);

    test('reads what the writer wrote, in the writer\'s types', () {
      final details = _details(readXlsxSheetDetails(bytes, name: 'التقرير'));
      expect(details.name, 'التقرير');
      expect(details.merges.map((m) => m.reference), <String>['A1:C1']);
      expect(details.comments, hasLength(2));
      expect(details.comments[0].cell, 'B2');
      expect(details.comments[0].text, 'تحقق من المبلغ');
      expect(details.comments[0].author, 'Ali');
      expect(details.comments[1].cell, 'A2');
      expect(details.comments[1].text, 'Second line\nhere');

      expect(details.styleAt(0, 0), _title);
      expect(details.styleAt(1, 1), _money);
      expect(
        details.styleAt(2, 2),
        const XlsxStyle(format: XlsxFormat.custom('0%')),
      );
    });

    test('a cell with the default look, or no cell, has no style', () {
      final details = _details(readXlsxSheetDetails(bytes, index: 1));
      expect(details.styleAt(1, 0), isNull);
      expect(details.styleAt(9, 9), isNull);
      expect(details.styleAt(-1, 0), isNull);
    });

    test('a sheet with none of them', () {
      final details = _details(readXlsxSheetDetails(bytes));
      expect(details.name, 'First');
      expect(details.merges, isEmpty);
      expect(details.comments, isEmpty);
    });

    test('theme colors read as null, other border lines as the nearest', () {
      final parts = workbookParts(
        '<row r="1"><c r="A1" s="1"/><c r="B1" s="2"/></row>',
        styles:
            '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
            '<font><b/><sz val="12"/><color theme="1"/><name val="Aptos"/></font>'
            '</fonts>'
            '<fills count="3"><fill><patternFill patternType="none"/></fill>'
            '<fill><patternFill patternType="gray125"/></fill>'
            '<fill><patternFill patternType="solid"><fgColor theme="4"/>'
            '</patternFill></fill></fills>'
            '<borders count="2"><border/><border><left style="hair">'
            '<color rgb="FF00FF00"/></left><right style="mediumDashDot"/>'
            '<top/><bottom style="double"/></border></borders>'
            '<cellXfs count="3"><xf/><xf fontId="1" fillId="2"/>'
            '<xf borderId="1" numFmtId="14"><alignment vertical="bottom"/>'
            '</xf></cellXfs>',
      );
      final details = _details(readXlsxSheetDetails(zipOf(parts)));
      expect(
        details.styleAt(0, 0),
        const XlsxStyle(font: XlsxFont(bold: true, size: 12, name: 'Aptos')),
      );
      expect(
        details.styleAt(0, 1),
        const XlsxStyle(
          border: XlsxBorder(
            left: XlsxLine.thin,
            right: XlsxLine.dashed,
            bottom: XlsxLine.doubled,
            color: XlsxColor(0x00FF00),
          ),
          format: XlsxFormat.custom('mm-dd-yy'),
        ),
      );
    });

    test('a merge that is not a range is damaged', () {
      final parts = workbookParts('')
        ..['xl/worksheets/sheet1.xml'] = Uint8List.fromList(
          '<worksheet><sheetData/><mergeCells><mergeCell ref="C1:A1"/>'
                  '</mergeCells></worksheet>'
              .codeUnits,
        );
      expect(_error(readXlsxSheetDetails(zipOf(parts))), XlsxReadError.damaged);
    });

    test('wrong arguments throw; a missing sheet fails', () {
      expect(
        () => readXlsxSheetDetails(bytes, index: 0, name: 'First'),
        throwsArgumentError,
      );
      expect(() => readXlsxSheetDetails(bytes, index: -1), throwsArgumentError);
      expect(
        _error(readXlsxSheetDetails(bytes, name: 'Nope')),
        XlsxReadError.sheetNotFound,
      );
    });
  });
}
