import 'dart:io';

import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';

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
        columnWidths: const <int>[30, 14, 18],
        rowStyles: const <int, XlsxStyle>{0: header},
        rows: <List<XlsxCell?>>[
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
        ],
      ),
    ]),
  );
}
