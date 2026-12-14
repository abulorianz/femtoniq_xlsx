import 'xlsx_range.dart';
import 'xlsx_style.dart';

/// How an [XlsxChart] draws its values.
enum XlsxChartType { column, bar, line, area, pie, doughnut }

/// One set of values of a chart, such as one column of a table.
final class XlsxSeries {
  const XlsxSeries(this.name, this.values, {this.color});

  final String name;

  /// The numbers, in one row or one column of the sheet of the chart.
  final XlsxRange values;

  /// `null` takes the next color of the package. A pie or a doughnut colors
  /// its slices itself and ignores this.
  final XlsxColor? color;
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
    this.dataLabels = false,
    this.legend = true,
    this.categoryTitle,
    this.valueTitle,
    this.stacked = false,
  }) : type = XlsxChartType.column;

  /// Horizontal bars, the first category at the top.
  const XlsxChart.bar({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
    this.dataLabels = false,
    this.legend = true,
    this.categoryTitle,
    this.valueTitle,
    this.stacked = false,
  }) : type = XlsxChartType.bar;

  const XlsxChart.line({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
    this.dataLabels = false,
    this.legend = true,
    this.categoryTitle,
    this.valueTitle,
  }) : type = XlsxChartType.line,
       stacked = false;

  const XlsxChart.area({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
    this.dataLabels = false,
    this.legend = true,
    this.categoryTitle,
    this.valueTitle,
    this.stacked = false,
  }) : type = XlsxChartType.area;

  /// Takes exactly one series.
  const XlsxChart.pie({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
    this.dataLabels = false,
    this.legend = true,
  }) : type = XlsxChartType.pie,
       categoryTitle = null,
       valueTitle = null,
       stacked = false;

  /// A pie with a hole. Takes exactly one series.
  const XlsxChart.doughnut({
    required this.cell,
    required this.categories,
    required this.series,
    this.title,
    this.width = 480,
    this.height = 280,
    this.dataLabels = false,
    this.legend = true,
  }) : type = XlsxChartType.doughnut,
       categoryTitle = null,
       valueTitle = null,
       stacked = false;

  final XlsxChartType type;
  final String cell;

  /// The labels, in one row or one column, as many as the values.
  final XlsxRange categories;

  final List<XlsxSeries> series;
  final String? title;

  /// In pixels, 1 to 10000.
  final int width;
  final int height;

  /// Writes each value on the chart; a pie or a doughnut writes percentages.
  final bool dataLabels;

  /// Names the colors below the chart.
  final bool legend;

  /// The name of the axis of the categories.
  final String? categoryTitle;

  /// The name of the axis of the values.
  final String? valueTitle;

  /// Piles the series on each other instead of placing them side by side.
  final bool stacked;
}
