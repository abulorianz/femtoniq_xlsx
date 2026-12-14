import 'xlsx_range.dart';

/// How an [XlsxChart] draws its values.
enum XlsxChartType { column, bar, line, pie }

/// One set of values of a chart, such as one column of a table.
final class XlsxSeries {
  const XlsxSeries(this.name, this.values);

  final String name;

  /// The numbers, in one row or one column of the sheet of the chart.
  final XlsxRange values;
}

/// A chart drawn from cells of its own sheet, its top left corner on [cell].
///
/// The file holds no copy of the values: the application that opens it reads
/// them from the cells.
final class XlsxChart {
  /// Vertical bars.
  const XlsxChart.column({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
  }) : type = XlsxChartType.column;

  /// Horizontal bars.
  const XlsxChart.bar({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
  }) : type = XlsxChartType.bar;

  const XlsxChart.line({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
  }) : type = XlsxChartType.line;

  /// Takes exactly one series.
  const XlsxChart.pie({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
  }) : type = XlsxChartType.pie;

  final XlsxChartType type;
  final String cell;

  /// The labels, in one row or one column, as many as the values.
  final XlsxRange categories;

  final List<XlsxSeries> series;
  final String? title;

  /// In pixels, 1 to 10000.
  final int width;
  final int height;
}
