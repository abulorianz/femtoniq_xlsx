import 'dart:io';

import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';

const XlsxStyle title = XlsxStyle(
  font: XlsxFont(bold: true, size: 14),
  align: XlsxAlign(horizontal: XlsxHorizontal.center),
);

const XlsxStyle header = XlsxStyle(
  font: XlsxFont(bold: true, color: XlsxColor(0xFFFFFF)),
  fill: XlsxColor(0x1F4E78),
  border: XlsxBorder.all(XlsxLine.thin),
  align: XlsxAlign(horizontal: XlsxHorizontal.center),
);

const XlsxStyle money = XlsxStyle(format: XlsxFormat.custom('#,##0 "IQD"'));

void main() {
  File('example.xlsx').writeAsBytesSync(
    encodeXlsx(<XlsxSheet>[
      XlsxSheet(
        name: 'Report',
        rowStyles: const <int, XlsxStyle>{0: title, 1: header},
        merges: const <XlsxRange>[XlsxRange('A1:C1')],
        freezeRows: 2,
        filter: const XlsxRange('A2:C4'),
        autoWidth: true,
        printSetup: const XlsxPrintSetup(
          paper: XlsxPaper.a4,
          landscape: true,
          fitToWidth: true,
          repeatRows: 2,
        ),
        rows: <List<XlsxCell?>>[
          const <XlsxCell?>[XlsxText('Sales report')],
          const <XlsxCell?>[
            XlsxText('Name'),
            XlsxText('Amount'),
            XlsxText('Date'),
          ],
          <XlsxCell?>[
            const XlsxText('Ali'),
            XlsxNumber('125000', style: money),
            XlsxDate(DateTime(2026, 12, 14)),
          ],
          <XlsxCell?>[
            const XlsxText('Sara'),
            XlsxNumber('90000', style: money),
            XlsxDate(DateTime(2026, 12, 15)),
          ],
          const <XlsxCell?>[],
          const <XlsxCell?>[
            XlsxText('Total'),
            XlsxFormula('SUM(B3:B4)', style: money),
          ],
        ],
      ),
    ]),
  );
}
