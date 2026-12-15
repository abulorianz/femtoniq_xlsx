// Writes showcase.xlsx, the workbook pictured in the README.
//
//   dart run tool/showcase.dart
import 'dart:io';

import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';

const XlsxColor white = XlsxColor(0xFFFFFF);
const XlsxColor navy = XlsxColor(0x1B1F5E);
const XlsxColor violet = XlsxColor(0x6C3CE1);
const XlsxColor pink = XlsxColor(0xFF3D81);
const XlsxColor cyan = XlsxColor(0x00B8D9);
const XlsxColor orange = XlsxColor(0xFF8A00);

const List<String> months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Laptops, phones and tablets sold in each month.
const List<List<int>> sales = <List<int>>[
  <int>[42, 68, 25], <int>[48, 72, 28], <int>[55, 81, 31], //
  <int>[51, 77, 36], <int>[63, 88, 34], <int>[70, 95, 41],
  <int>[66, 102, 45], <int>[74, 110, 43], <int>[82, 104, 52],
  <int>[88, 121, 57], <int>[97, 135, 63], <int>[115, 158, 74],
];

XlsxStyle banner(XlsxColor fill, double size) => XlsxStyle(
  font: XlsxFont(bold: true, size: size, color: white),
  fill: fill,
  align: const XlsxAlign(
    horizontal: XlsxHorizontal.center,
    vertical: XlsxVertical.center,
  ),
);

XlsxStyle cell(XlsxColor fill, {bool bold = false}) => XlsxStyle(
  font: XlsxFont(bold: bold, color: navy),
  fill: fill,
  border: const XlsxBorder.all(XlsxLine.thin, color: white),
  align: const XlsxAlign(horizontal: XlsxHorizontal.center),
  format: const XlsxFormat.custom('#,##0'),
);

List<XlsxCell?> header() => <XlsxCell?>[
  for (final (String text, XlsxColor fill) in <(String, XlsxColor)>[
    ('Month', navy),
    ('Laptops', violet),
    ('Phones', pink),
    ('Tablets', cyan),
    ('Total', orange),
    ('Rating', navy),
  ])
    XlsxText(text, style: banner(fill, 12)),
];

List<XlsxCell?> month(int index) {
  final List<int> sold = sales[index];
  final int row = index + 4;
  final int total = sold.fold(0, (int sum, int value) => sum + value);
  final XlsxStyle plain = cell(XlsxColor(index.isEven ? 0xF3EFFF : 0xFFFFFF));
  return <XlsxCell?>[
    XlsxText(months[index], style: plain),
    for (final int value in sold) XlsxNumber('$value', style: plain),
    XlsxFormula('SUM(B$row:D$row)', style: plain),
    XlsxText(
      total >= 250 ? 'Excellent' : (total >= 180 ? 'Good' : 'Growing'),
      style: plain,
    ),
  ];
}

const XlsxRange categories = XlsxRange('A4:A15');

const List<XlsxSeries> products = <XlsxSeries>[
  XlsxSeries('Laptops', XlsxRange('B4:B15'), color: violet),
  XlsxSeries('Phones', XlsxRange('C4:C15'), color: pink),
  XlsxSeries('Tablets', XlsxRange('D4:D15'), color: cyan),
];

void main() {
  final XlsxStyle totals = cell(const XlsxColor(0xFFE8A3), bold: true);
  File('showcase.xlsx').writeAsBytesSync(
    encodeXlsx(<XlsxSheet>[
      XlsxSheet(
        name: 'Dashboard',
        columnWidths: const <int>[
          14,
          13,
          13,
          13,
          14,
          12,
          3,
          12,
          12,
          12,
          12,
          12,
          12,
        ],
        merges: const <XlsxRange>[XlsxRange('A1:M1'), XlsxRange('A2:M2')],
        filter: const XlsxRange('A3:F15'),
        conditionalFormats: const <XlsxConditionalFormat>[
          XlsxConditionalFormat.containsText(
            XlsxRange('F4:F15'),
            'Excellent',
            fill: XlsxColor(0x00C48C),
            textColor: white,
          ),
          XlsxConditionalFormat.containsText(
            XlsxRange('F4:F15'),
            'Good',
            fill: XlsxColor(0xFFC400),
            textColor: navy,
          ),
          XlsxConditionalFormat.containsText(
            XlsxRange('F4:F15'),
            'Growing',
            fill: XlsxColor(0xFF6B6B),
            textColor: white,
          ),
          XlsxConditionalFormat.greaterThan(
            XlsxRange('E4:E15'),
            '249',
            fill: XlsxColor(0xFFD6E7),
            textColor: XlsxColor(0xC2185B),
          ),
        ],
        charts: const <XlsxChart>[
          XlsxChart.column(
            cell: 'H4',
            width: 534,
            height: 260,
            title: 'Monthly sales by product',
            categories: categories,
            series: products,
            stacked: true,
          ),
          XlsxChart.line(
            cell: 'A19',
            width: 385,
            title: 'Trend',
            categories: categories,
            series: products,
          ),
          XlsxChart.doughnut(
            cell: 'E19',
            width: 385,
            title: 'Share of the year',
            dataLabels: true,
            categories: XlsxRange('B3:D3'),
            series: <XlsxSeries>[XlsxSeries('Units', XlsxRange('B16:D16'))],
          ),
          XlsxChart.area(
            cell: 'J19',
            width: 356,
            title: 'Phones',
            legend: false,
            categories: categories,
            series: <XlsxSeries>[
              XlsxSeries('Phones', XlsxRange('C4:C15'), color: orange),
            ],
          ),
        ],
        rows: <List<XlsxCell?>>[
          <XlsxCell?>[XlsxText('Sales Dashboard', style: banner(navy, 22))],
          <XlsxCell?>[
            XlsxText(
              'Created in pure Dart with femtoniq_xlsx_writer',
              style: banner(violet, 12),
            ),
          ],
          header(),
          for (int index = 0; index < months.length; index++) month(index),
          <XlsxCell?>[
            XlsxText('Year', style: totals),
            for (final String column in <String>['B', 'C', 'D', 'E'])
              XlsxFormula('SUM(${column}4:${column}15)', style: totals),
            XlsxText('', style: totals),
          ],
        ],
      ),
    ]),
  );
  stdout.writeln('Wrote showcase.xlsx');
}
