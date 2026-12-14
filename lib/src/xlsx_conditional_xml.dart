import 'xlsx_conditional_format.dart';
import 'xlsx_limits.dart';
import 'xlsx_range.dart';
import 'xlsx_reference.dart';
import 'xlsx_style_sheet.dart';
import 'xlsx_validation_xml.dart';
import 'xlsx_xml.dart';

/// The `conditionalFormatting` elements, one per format.
///
/// Throws [ArgumentError] for a format Excel would not take.
String conditionalFormatsXml(
  List<XlsxConditionalFormat> formats,
  XlsxStyleSheet styles,
) {
  final out = StringBuffer();
  for (var i = 0; i < formats.length; i++) {
    final format = formats[i];
    final area = areaOf(format.range);
    final fill = format.fill;
    final textColor = format.textColor;
    if (fill == null && textColor == null) {
      throw ArgumentError.value(
        format.range.reference,
        'conditionalFormats',
        'no color',
      );
    }
    final dxf = styles.differentialIndexOf(fill: fill, textColor: textColor);
    out.write(
      '<conditionalFormatting sqref="${referenceOf(area)}">'
      '<cfRule dxfId="$dxf" priority="${i + 1}" ${_rule(format, area)}'
      '</cfRule></conditionalFormatting>',
    );
  }
  return out.toString();
}

/// The rest of the `cfRule` element from its type on, without its end tag.
String _rule(XlsxConditionalFormat format, CellArea area) {
  if (format.condition == XlsxCondition.containsText) {
    final text = format.first;
    if (text.isEmpty || text.length > _maxSearch) {
      throw ArgumentError.value(text, 'text', 'not 1 to $_maxSearch letters');
    }
    final quoted = text.replaceAll('"', '""');
    final cell = '${columnName(area.firstColumn)}${area.firstRow + 1}';
    final formula = 'NOT(ISERROR(SEARCH("$quoted",$cell)))';
    if (formula.length > maxFormula) {
      throw ArgumentError.value(text, 'text', 'too long');
    }
    return 'type="containsText" operator="containsText" '
        'text="${escapeXml(text)}"><formula>${escapeXml(formula)}</formula>';
  }
  final first = numberFormula(format.first, 'value');
  final second = format.second;
  var formulas = '<formula>$first</formula>';
  if (second != null) {
    final upper = numberFormula(second, 'max');
    if (double.parse(first) > double.parse(upper)) {
      throw ArgumentError.value(second, 'max', 'below min');
    }
    formulas += '<formula>$upper</formula>';
  }
  final operator = switch (format.condition) {
    XlsxCondition.equalTo => 'equal',
    _ => format.condition.name,
  };
  return 'type="cellIs" operator="$operator">$formulas';
}

// What Excel searches for is at most this long.
const int _maxSearch = 255;
