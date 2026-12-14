import 'dart:io';

import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';

void main() {
  File('example.xlsx').writeAsBytesSync(
    encodeXlsx(<XlsxSheet>[
      XlsxSheet(
        name: 'Report',
        columnWidths: const <int>[30, 14],
        boldRows: const <int>{0},
        rows: <List<XlsxCell?>>[
          const <XlsxCell?>[XlsxText('Name'), XlsxText('Amount')],
          <XlsxCell?>[const XlsxText('Ali'), XlsxNumber('125000.250')],
        ],
      ),
    ]),
  );
}
