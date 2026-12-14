import 'xlsx_range.dart';
import 'xlsx_style.dart';

/// The comparison of an [XlsxConditionalFormat].
enum XlsxCondition { greaterThan, lessThan, between, equalTo, containsText }

/// Colors the cells of [range] whose value meets [condition]. At least one of
/// [fill] and [textColor] is needed.
///
/// Where two formats match one cell, the one listed first wins.
final class XlsxConditionalFormat {
  /// Numbers above [value], given as plain decimal text.
  const XlsxConditionalFormat.greaterThan(
    this.range,
    String value, {
    this.fill,
    this.textColor,
  }) : condition = XlsxCondition.greaterThan,
       first = value,
       second = null;

  /// Numbers below [value].
  const XlsxConditionalFormat.lessThan(
    this.range,
    String value, {
    this.fill,
    this.textColor,
  }) : condition = XlsxCondition.lessThan,
       first = value,
       second = null;

  /// Numbers from [min] to [max], both included.
  const XlsxConditionalFormat.between(
    this.range,
    String min,
    String max, {
    this.fill,
    this.textColor,
  }) : condition = XlsxCondition.between,
       first = min,
       second = max;

  /// Numbers equal to [value].
  const XlsxConditionalFormat.equalTo(
    this.range,
    String value, {
    this.fill,
    this.textColor,
  }) : condition = XlsxCondition.equalTo,
       first = value,
       second = null;

  /// Cells whose text holds [text], in any letter case.
  const XlsxConditionalFormat.containsText(
    this.range,
    String text, {
    this.fill,
    this.textColor,
  }) : condition = XlsxCondition.containsText,
       first = text,
       second = null;

  final XlsxRange range;
  final XlsxCondition condition;

  /// The number or the text compared with.
  final String first;

  /// The upper number of [XlsxCondition.between].
  final String? second;

  final XlsxColor? fill;
  final XlsxColor? textColor;
}
