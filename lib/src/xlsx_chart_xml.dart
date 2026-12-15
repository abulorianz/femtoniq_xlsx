import 'xlsx_chart.dart';
import 'xlsx_range.dart';
import 'xlsx_reference.dart';
import 'xlsx_style.dart';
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
const String _gridColor = 'E7E7E7';
const String _axisColor = 'BFBFBF';
const String _textColor = '595959';
const String _titleColor = '262626';
const String _white = 'FFFFFF';

// Line widths in English Metric Units.
const int _thin = 9525;
const int _thick = 28575;

/// The `chartN.xml` part of [chart], which is on the sheet [sheet].
///
/// Throws [ArgumentError] for a chart Excel would not take.
String chartXml(XlsxChart chart, String sheet) {
  final round = _isRound(chart.type);
  if (chart.series.isEmpty || (round && chart.series.length > 1)) {
    throw ArgumentError.value(
      chart.series.length,
      'series',
      round ? 'a pie takes one' : 'none',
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
      '${_look(chart.type, _color(one.color, i), count)}'
      '${chart.dataLabels ? _dataLabels(chart) : ''}'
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
      '${title == null ? '' : _title(title, 1400)}'
      '<c:autoTitleDeleted val="${title == null ? 1 : 0}"/>'
      '<c:plotArea><c:layout/>${_plot(chart, series.toString())}'
      '</c:plotArea>'
      '${chart.legend ? '<c:legend><c:legendPos val="b"/><c:overlay val="0"/></c:legend>' : ''}'
      '<c:plotVisOnly val="1"/><c:dispBlanksAs val="gap"/></c:chart>'
      '<c:spPr>${_fill(_white)}${_line(_axisColor, _thin)}</c:spPr>'
      '${_text(900, _textColor)}</c:chartSpace>';
}

bool _isRound(XlsxChartType type) =>
    type == XlsxChartType.pie || type == XlsxChartType.doughnut;

String _color(XlsxColor? color, int index) {
  if (color == null) return _colors[index % _colors.length];
  if (color.rgb < 0 || color.rgb > 0xFFFFFF) {
    throw ArgumentError.value(color.rgb, 'color', 'not 0x000000 to 0xFFFFFF');
  }
  return color.rgb.toRadixString(16).padLeft(6, '0').toUpperCase();
}

/// How a series is drawn: in [color], or for the [count] slices of a pie one
/// color each.
String _look(XlsxChartType type, String color, int count) {
  switch (type) {
    case XlsxChartType.column || XlsxChartType.bar:
      return '<c:spPr>${_fill(color)}</c:spPr>'
          '<c:invertIfNegative val="0"/>';
    case XlsxChartType.area:
      return '<c:spPr>${_fill(color)}</c:spPr>';
    case XlsxChartType.line:
      return '<c:spPr>${_line(color, _thick)}</c:spPr>'
          '<c:marker><c:symbol val="circle"/><c:size val="6"/>'
          '<c:spPr>${_fill(color)}${_line(color, _thin)}</c:spPr></c:marker>';
    case XlsxChartType.pie || XlsxChartType.doughnut:
      final slices = StringBuffer();
      for (var i = 0; i < count; i++) {
        slices.write(
          '<c:dPt><c:idx val="$i"/><c:bubble3D val="0"/>'
          '<c:spPr>${_fill(_colors[i % _colors.length])}'
          '${_line(_white, _thick)}</c:spPr></c:dPt>',
        );
      }
      return slices.toString();
  }
}

/// The values written on a series, inside or beside its shapes.
String _dataLabels(XlsxChart chart) {
  final round = _isRound(chart.type);
  final position = switch (chart.type) {
    XlsxChartType.column ||
    XlsxChartType.bar => chart.stacked ? 'ctr' : 'outEnd',
    XlsxChartType.line => 't',
    // Excel takes no position for these.
    XlsxChartType.area || XlsxChartType.pie || XlsxChartType.doughnut => null,
  };
  // Text over a filled shape is white.
  final over = round || (chart.stacked && chart.type != XlsxChartType.area);
  return '<c:dLbls><c:spPr><a:noFill/></c:spPr>'
      '${_text(900, over ? _white : _textColor)}'
      '${position == null ? '' : '<c:dLblPos val="$position"/>'}'
      '<c:showLegendKey val="0"/><c:showVal val="${round ? 0 : 1}"/>'
      '<c:showCatName val="0"/><c:showSerName val="0"/>'
      '<c:showPercent val="${round ? 1 : 0}"/>'
      '<c:showBubbleSize val="0"/></c:dLbls>';
}

String _fill(String color) =>
    '<a:solidFill><a:srgbClr val="$color"/></a:solidFill>';

/// A line [width] wide, in English Metric Units.
String _line(String color, int width) =>
    '<a:ln w="$width">${_fill(color)}</a:ln>';

/// The text style of an element; [size] is in hundredths of a point.
String _text(int size, String color) =>
    '<c:txPr><a:bodyPr/><a:p><a:pPr>'
    '<a:defRPr sz="$size">${_fill(color)}</a:defRPr>'
    '</a:pPr><a:endParaRPr lang="en-US"/></a:p></c:txPr>';

String _title(String title, int size) =>
    '<c:title><c:tx><c:rich><a:bodyPr/><a:p><a:pPr>'
    '<a:defRPr sz="$size" b="1">${_fill(_titleColor)}</a:defRPr></a:pPr>'
    '<a:r><a:rPr lang="en-US" sz="$size" b="1">${_fill(_titleColor)}</a:rPr>'
    '<a:t>${escapeXml(title)}</a:t></a:r></a:p></c:rich></c:tx>'
    '<c:overlay val="0"/></c:title>';

String _plot(XlsxChart chart, String series) {
  const axisIds = '<c:axId val="1"/><c:axId val="2"/>';
  final horizontal = chart.type == XlsxChartType.bar;
  final stacked = chart.stacked;
  return switch (chart.type) {
    XlsxChartType.column || XlsxChartType.bar =>
      '<c:barChart><c:barDir val="${horizontal ? 'bar' : 'col'}"/>'
          '<c:grouping val="${stacked ? 'stacked' : 'clustered'}"/>'
          '<c:varyColors val="0"/>$series<c:gapWidth val="60"/>'
          '${stacked ? '<c:overlap val="100"/>' : ''}'
          '$axisIds</c:barChart>${_axes(chart)}',
    XlsxChartType.line =>
      '<c:lineChart><c:grouping val="standard"/><c:varyColors val="0"/>'
          '$series<c:marker val="1"/>$axisIds</c:lineChart>${_axes(chart)}',
    XlsxChartType.area =>
      '<c:areaChart>'
          '<c:grouping val="${stacked ? 'stacked' : 'standard'}"/>'
          '<c:varyColors val="0"/>$series$axisIds</c:areaChart>'
          '${_axes(chart)}',
    XlsxChartType.pie =>
      '<c:pieChart><c:varyColors val="1"/>$series'
          '<c:firstSliceAng val="0"/></c:pieChart>',
    XlsxChartType.doughnut =>
      '<c:doughnutChart><c:varyColors val="1"/>$series'
          '<c:firstSliceAng val="0"/><c:holeSize val="55"/>'
          '</c:doughnutChart>',
  };
}

/// The category axis and the value axis of [chart].
String _axes(XlsxChart chart) {
  const noTicks =
      '<c:majorTickMark val="none"/><c:minorTickMark val="none"/>'
      '<c:tickLblPos val="nextTo"/>';
  // Horizontal bars run from the top down, with the values still below.
  final horizontal = chart.type == XlsxChartType.bar;
  final categoryTitle = chart.categoryTitle;
  final valueTitle = chart.valueTitle;
  return '<c:catAx><c:axId val="1"/><c:scaling>'
      '<c:orientation val="${horizontal ? 'maxMin' : 'minMax'}"/></c:scaling>'
      '<c:delete val="0"/><c:axPos val="${horizontal ? 'l' : 'b'}"/>'
      '${categoryTitle == null ? '' : _title(categoryTitle, 1000)}'
      '$noTicks<c:spPr>${_line(_axisColor, _thin)}</c:spPr>'
      '<c:crossAx val="2"/></c:catAx>'
      '<c:valAx><c:axId val="2"/>'
      '<c:scaling><c:orientation val="minMax"/></c:scaling>'
      '<c:delete val="0"/><c:axPos val="${horizontal ? 'b' : 'l'}"/>'
      '<c:majorGridlines><c:spPr>${_line(_gridColor, _thin)}</c:spPr>'
      '</c:majorGridlines>'
      '${valueTitle == null ? '' : _title(valueTitle, 1000)}'
      '<c:numFmt formatCode="General" sourceLinked="1"/>'
      '$noTicks<c:spPr><a:ln><a:noFill/></a:ln></c:spPr>'
      '<c:crossAx val="1"/>'
      '${horizontal ? '<c:crosses val="max"/>' : ''}</c:valAx>';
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
