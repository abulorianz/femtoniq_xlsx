import 'dart:convert';
import 'dart:io';

import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';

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

// Stays editable although the sheet is protected.
const XlsxStyle status = XlsxStyle(locked: false);

// A small striped picture standing in for a logo.
final String logo =
    'iVBORw0KGgoAAAANSUhEUgAAAHgAAAAoCAIAAAC6iKlyAAAAZ0lEQVR42u3aUQ0AIAhF'
    'UZrYiDy2lxIM3TzsBmDn+8XKrYECAWjQAg0aNAXQX0Cf1ut9+uXfQIMGDRo0aNCgQYMG'
    'DRo0aNCgQYMGDRo0aNCgQYMGDRo0aNCgDWgslQQaNGiBBi3Q1yoWyvxHzAPFnQAAAABJ'
    'RU5ErkJggg==';

void main() {
  final file = File('example.xlsx');
  file.writeAsBytesSync(
    encodeXlsx(<XlsxSheet>[
      XlsxSheet(
        name: 'Report',
        rowStyles: const <int, XlsxStyle>{0: title, 1: header},
        merges: const <XlsxRange>[XlsxRange('A1:D1')],
        freezeRows: 2,
        filter: const XlsxRange('A2:D4'),
        autoWidth: true,
        printSetup: const XlsxPrintSetup(
          paper: XlsxPaper.a4,
          landscape: true,
          fitToWidth: true,
          repeatRows: 2,
        ),
        validations: const <XlsxValidation>[
          XlsxValidation.list(XlsxRange('D3:D4'), <String>['Paid', 'Due']),
        ],
        conditionalFormats: const <XlsxConditionalFormat>[
          XlsxConditionalFormat.greaterThan(
            XlsxRange('B3:B4'),
            '100000',
            fill: XlsxColor(0xC6EFCE),
          ),
        ],
        links: const <XlsxHyperlink>[XlsxHyperlink('A6', 'https://dart.dev')],
        comments: const <XlsxComment>[XlsxComment('B2', 'Amounts in IQD')],
        protection: const XlsxProtection(),
        images: <XlsxImage>[
          XlsxImage(
            cell: 'F1',
            bytes: base64Decode(logo),
            width: 120,
            height: 40,
          ),
        ],
        charts: const <XlsxChart>[
          XlsxChart.column(
            cell: 'F4',
            title: 'Sales',
            dataLabels: true,
            legend: false,
            valueTitle: 'IQD',
            categories: XlsxRange('A3:A4'),
            series: <XlsxSeries>[XlsxSeries('Amount', XlsxRange('B3:B4'))],
          ),
        ],
        rows: <List<XlsxCell?>>[
          const <XlsxCell?>[XlsxText('Sales report')],
          const <XlsxCell?>[
            XlsxText('Name'),
            XlsxText('Amount'),
            XlsxText('Date'),
            XlsxText('Status'),
          ],
          <XlsxCell?>[
            const XlsxText('Ali'),
            XlsxNumber('125000', style: money),
            XlsxDate(DateTime(2026, 12, 14)),
            const XlsxText('Paid', style: status),
          ],
          <XlsxCell?>[
            const XlsxText('Sara'),
            XlsxNumber('90000', style: money),
            XlsxDate(DateTime(2026, 12, 15)),
            const XlsxText('Due', style: status),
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

  // Read it back, within limits fit for a file someone sent.
  final result = decodeXlsxSheet(
    file.readAsBytesSync(),
    limits: const XlsxReadLimits(maxFileBytes: 32 * 1024 * 1024),
  );
  switch (result) {
    case XlsxReadSuccess(:final value):
      for (final row in value.rows) {
        print(row.map(_show).join(' | '));
      }
    case XlsxReadFailure(:final error):
      print('Could not read the file: ${error.name}');
  }
}

String _show(XlsxValue? value) => switch (value) {
  null => '',
  XlsxTextValue(:final value) => value,
  XlsxNumberValue(:final value) => value,
  XlsxDateValue(:final value) => value.toIso8601String().substring(0, 10),
  XlsxDateTimeValue(:final value) => value.toIso8601String(),
  XlsxBoolValue(:final value) => '$value',
  XlsxErrorValue(:final code) => code,
};
