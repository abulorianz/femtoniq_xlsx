import 'xlsx_chart.dart';
import 'xlsx_range.dart';
import 'xlsx_reference.dart';
import 'xlsx_xml.dart';

const String _chartNamespace =
    'http://schemas.openxmlformats.org/drawingml/2006/chart';
const String _drawingNamespace =
    'http://schemas.openxmlformats.org/drawingml/2006/main';

// The colors of series, or of the slices of a pie, taken in turn. They are
// written out because the file has no theme to name them.
const List<String> _colors = <String>[
  '1F4E78',
  'ED7D31',
  '70AD47',
  'FFC000',
  '5B9BD5',
  '7F7F7F',
];
const String _gridColor = 'D9D9D9';

/// The `chartN.xml` part of [chart], which is on the sheet [sheet].
///
/// Throws [ArgumentError] for a chart Excel would not take.
String chartXml(XlsxChart chart, String sheet) {
  final pie = chart.type == XlsxChartType.pie;
  if (chart.series.isEmpty || (pie && chart.series.length > 1)) {
    throw ArgumentError.value(
      chart.series.length,
      'series',
      pie ? 'a pie takes one' : 'none',
    );
  }
  final labels = areaOf(chart.categories);
  final count = _length(chart.categories, labels);
  final categories = _reference(sheet, labels);
  final series = StringBuffer();
  for (var i = 0; i < chart.series.length; i++) {
    final one = chart.series[i];
    final area = areaOf(one.values);
    if (_length(one.values, area) != count) {
      throw ArgumentError.value(
        one.values.reference,
        'values',
        'not as many as the categories',
      );
    }
    series.write(
      '<c:ser><c:idx val="$i"/><c:order val="$i"/>'
      '<c:tx><c:v>${escapeXml(one.name)}</c:v></c:tx>'
      '${_look(chart.type, i, count)}'
      '<c:cat><c:strRef><c:f>$categories</c:f></c:strRef></c:cat>'
      '<c:val><c:numRef><c:f>${_reference(sheet, area)}</c:f></c:numRef>'
      '</c:val>'
      '${chart.type == XlsxChartType.line ? '<c:smooth val="0"/>' : ''}'
      '</c:ser>',
    );
  }
  final title = chart.title;
  return '<c:chartSpace xmlns:c="$_chartNamespace" '
      'xmlns:a="$_drawingNamespace"><c:roundedCorners val="0"/><c:chart>'
      '${title == null ? '' : _title(title)}'
      '<c:autoTitleDeleted val="${title == null ? 1 : 0}"/>'
      '<c:plotArea><c:layout/>${_plot(chart.type, series.toString())}'
      '</c:plotArea>'
      '<c:legend><c:legendPos val="b"/><c:overlay val="0"/></c:legend>'
      '<c:plotVisOnly val="1"/></c:chart></c:chartSpace>';
}

/// How the series at [index] is drawn: its color, and for a line its marker.
/// The [count] slices of a pie get a color each.
String _look(XlsxChartType type, int index, int count) {
  final color = _colors[index % _colors.length];
  switch (type) {
    case XlsxChartType.column || XlsxChartType.bar:
      return '<c:spPr>${_fill(color)}</c:spPr>'
          '<c:invertIfNegative val="0"/>';
    case XlsxChartType.line:
      return '<c:spPr>${_line(color, 28575)}</c:spPr>'
          '<c:marker><c:symbol val="circle"/>'
          '<c:spPr>${_fill(color)}${_line(color, 9525)}</c:spPr></c:marker>';
    case XlsxChartType.pie:
      final slices = StringBuffer();
      for (var i = 0; i < count; i++) {
        slices.write(
          '<c:dPt><c:idx val="$i"/><c:bubble3D val="0"/>'
          '<c:spPr>${_fill(_colors[i % _colors.length])}</c:spPr></c:dPt>',
        );
      }
      return slices.toString();
  }
}

String _fill(String color) =>
    '<a:solidFill><a:srgbClr val="$color"/></a:solidFill>';

/// A line [width] wide, in English Metric Units.
String _line(String color, int width) =>
    '<a:ln w="$width">${_fill(color)}</a:ln>';

String _title(String title) =>
    '<c:title><c:tx><c:rich><a:bodyPr/><a:p><a:r>'
    '<a:t>${escapeXml(title)}</a:t></a:r></a:p></c:rich></c:tx>'
    '<c:overlay val="0"/></c:title>';

String _plot(XlsxChartType type, String series) {
  const axisIds = '<c:axId val="1"/><c:axId val="2"/>';
  final horizontal = type == XlsxChartType.bar;
  final axes =
      '<c:catAx><c:axId val="1"/>'
      '<c:scaling><c:orientation val="minMax"/></c:scaling>'
      '<c:delete val="0"/><c:axPos val="${horizontal ? 'l' : 'b'}"/>'
      '<c:crossAx val="2"/></c:catAx>'
      '<c:valAx><c:axId val="2"/>'
      '<c:scaling><c:orientation val="minMax"/></c:scaling>'
      '<c:delete val="0"/><c:axPos val="${horizontal ? 'b' : 'l'}"/>'
      '<c:majorGridlines><c:spPr>${_line(_gridColor, 9525)}</c:spPr>'
      '</c:majorGridlines><c:numFmt formatCode="General" sourceLinked="1"/>'
      '<c:crossAx val="1"/></c:valAx>';
  return switch (type) {
    XlsxChartType.column || XlsxChartType.bar =>
      '<c:barChart><c:barDir val="${horizontal ? 'bar' : 'col'}"/>'
          '<c:grouping val="clustered"/><c:varyColors val="0"/>'
          '$series$axisIds</c:barChart>$axes',
    XlsxChartType.line =>
      '<c:lineChart><c:grouping val="standard"/><c:varyColors val="0"/>'
          '$series<c:marker val="1"/>$axisIds</c:lineChart>$axes',
    XlsxChartType.pie =>
      '<c:pieChart><c:varyColors val="1"/>$series'
          '<c:firstSliceAng val="0"/></c:pieChart>',
  };
}

/// How many cells the one row or column of [range] has.
int _length(XlsxRange range, CellArea area) {
  if (area.firstRow != area.lastRow && area.firstColumn != area.lastColumn) {
    throw ArgumentError.value(
      range.reference,
      'reference',
      'not one row or one column',
    );
  }
  return area.lastRow - area.firstRow + area.lastColumn - area.firstColumn + 1;
}

/// `'Sheet'!$A$1:$A$3`, escaped for XML.
String _reference(String sheet, CellArea area) => escapeXml(
  "'${sheet.replaceAll("'", "''")}'!"
  '\$${columnName(area.firstColumn)}\$${area.firstRow + 1}'
  ':\$${columnName(area.lastColumn)}\$${area.lastRow + 1}',
);
