import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

import 'helpers.dart';

final Uint8List _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, //
]);
final Uint8List _jpeg = Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0xE0]);

const _labels = XlsxRange('A2:A4');
const _series = [XlsxSeries('A & B', XlsxRange('B2:B4'))];

XlsxImage _image(Uint8List bytes, {String cell = 'C2', int width = 10}) =>
    XlsxImage(cell: cell, bytes: bytes, width: width, height: 20);

void main() {
  test('stores pictures whole and numbers them across sheets', () {
    final bytes = encodeXlsx([
      XlsxSheet(name: 'A', rows: const [], images: [_image(_jpeg)]),
      XlsxSheet(name: 'B', rows: const [], images: [_image(_jpeg)]),
    ]);
    final files = {
      for (final file in ZipDecoder().decodeBytes(bytes))
        file.name: file.content as List<int>,
    };
    expect(files['xl/media/image1.jpeg'], _jpeg);
    expect(files['xl/media/image2.jpeg'], _jpeg);
  });

  test('writes a drawing, its relations and content types', () {
    const charts = [
      XlsxChart.column(
        cell: 'D1',
        title: 'T <1>',
        categories: _labels,
        series: _series,
      ),
      XlsxChart.bar(cell: 'D20', categories: _labels, series: _series),
      XlsxChart.line(cell: 'M1', categories: _labels, series: _series),
      XlsxChart.pie(cell: 'M20', categories: _labels, series: _series),
    ];
    final bytes = encodeXlsx([
      XlsxSheet(
        name: "it's",
        rows: const [],
        charts: charts,
        comments: const [XlsxComment('A1', 'x')],
      ),
    ]);
    final files = {
      for (final file in ZipDecoder().decodeBytes(bytes))
        file.name: String.fromCharCodes(file.content as List<int>),
    };
    final sheet = files['xl/worksheets/sheet1.xml']!;
    expect(
      sheet,
      contains('<drawing r:id="rIdDrawing"/><legacyDrawing r:id="rIdShapes"/>'),
    );
    final drawing = files['xl/drawings/drawing1.xml']!;
    expect('<xdr:oneCellAnchor>'.allMatches(drawing), hasLength(4));
    expect(drawing, contains('<xdr:col>3</xdr:col>'));
    expect(drawing, contains('cx="4572000" cy="2667000"'));
    final column = files['xl/charts/chart1.xml']!;
    expect(column, contains("'it''s'!\$B\$2:\$B\$4"));
    expect(column, contains('A &amp; B'));
    expect(column, contains('T &lt;1&gt;'));
    expect(files['xl/charts/chart2.xml'], contains('<c:barDir val="bar"/>'));
    expect(files['xl/charts/chart3.xml'], contains('<c:lineChart>'));
    expect(files['xl/charts/chart4.xml'], contains('<c:pieChart>'));
    expect(files['[Content_Types].xml'], contains('/xl/charts/chart4.xml'));
  });

  test('writes labels, axis titles, stacking and series colors', () {
    const colored = [
      XlsxSeries('s', XlsxRange('B2:B4'), color: XlsxColor(0x2E75B6)),
    ];
    final parts = partsOf(const [
      XlsxSheet(
        name: 'A',
        rows: [],
        charts: [
          XlsxChart.column(
            cell: 'D1',
            categories: _labels,
            series: colored,
            stacked: true,
            dataLabels: true,
            legend: false,
            categoryTitle: 'Who',
            valueTitle: 'IQD',
          ),
          XlsxChart.doughnut(
            cell: 'M1',
            categories: _labels,
            series: _series,
            dataLabels: true,
          ),
          XlsxChart.area(cell: 'D20', categories: _labels, series: _series),
        ],
      ),
    ]);
    final column = parts['xl/charts/chart1.xml']!;
    expect(column, contains('<c:grouping val="stacked"/>'));
    expect(column, contains('<c:overlap val="100"/>'));
    expect(column, contains('<c:dLblPos val="ctr"/>'));
    expect(column, contains('<a:t>Who</a:t>'));
    expect(column, contains('<a:t>IQD</a:t>'));
    expect(column, contains('2E75B6'));
    expect(column, isNot(contains('<c:legend>')));
    final doughnut = parts['xl/charts/chart2.xml']!;
    expect(doughnut, contains('<c:holeSize val="55"/>'));
    expect(doughnut, contains('<c:showPercent val="1"/>'));
    expect(parts['xl/charts/chart3.xml'], contains('<c:areaChart>'));
  });

  test('refuses what cannot be drawn', () {
    final sheets = <XlsxSheet>[
      XlsxSheet(
        name: 'A',
        rows: const [],
        images: [_image(Uint8List.fromList('GIF89a'.codeUnits))],
      ),
      XlsxSheet(name: 'A', rows: const [], images: [_image(_png, width: 0)]),
      XlsxSheet(
        name: 'A',
        rows: const [],
        images: [_image(_png, cell: 'C')],
      ),
      for (final chart in const [
        XlsxChart.line(cell: 'A1', categories: _labels, series: []),
        XlsxChart.pie(
          cell: 'A1',
          categories: _labels,
          series: [..._series, ..._series],
        ),
        XlsxChart.line(
          cell: 'A1',
          categories: XlsxRange('A2:B4'),
          series: _series,
        ),
        XlsxChart.line(
          cell: 'A1',
          categories: XlsxRange('A2:A3'),
          series: _series,
        ),
      ])
        XlsxSheet(name: 'A', rows: const [], charts: [chart]),
    ];
    for (final sheet in sheets) {
      expect(() => encodeXlsx([sheet]), throwsArgumentError);
    }
  });
}
