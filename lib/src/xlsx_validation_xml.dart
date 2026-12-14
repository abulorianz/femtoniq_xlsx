import 'xlsx_cell.dart';
import 'xlsx_date_value.dart';
import 'xlsx_range.dart';
import 'xlsx_validation.dart';
import 'xlsx_xml.dart';

// Excel's limit for a list written into the rule.
const int _maxList = 255;

/// The `dataValidations` element, or empty without [validations].
///
/// Throws [ArgumentError] for a rule Excel would not take.
String validationsXml(List<XlsxValidation> validations) {
  if (validations.isEmpty) return '';
  final areas = <CellArea>[];
  final out = StringBuffer('<dataValidations count="${validations.length}">');
  for (final validation in validations) {
    final area = areaOf(validation.range);
    if (areas.any((other) => overlaps(area, other))) {
      _refuse(validation, 'overlaps another validation');
    }
    areas.add(area);
    final (type, operator, formulas) = switch (validation) {
      XlsxListValidation() => ('list', null, <String>[_list(validation)]),
      XlsxNumberValidation(:final min, :final max) => _bounds(
        validation,
        'decimal',
        min == null ? null : numberFormula(min, 'min'),
        max == null ? null : numberFormula(max, 'max'),
      ),
      XlsxDateValidation(:final from, :final to) => _bounds(
        validation,
        'date',
        from == null ? null : _day(from, 'from'),
        to == null ? null : _day(to, 'to'),
      ),
    };
    out.write(
      '<dataValidation type="$type"'
      '${operator == null ? '' : ' operator="$operator"'}'
      ' allowBlank="1" showErrorMessage="1" sqref="${referenceOf(area)}">',
    );
    for (var i = 0; i < formulas.length; i++) {
      out.write('<formula${i + 1}>${formulas[i]}</formula${i + 1}>');
    }
    out.write('</dataValidation>');
  }
  out.write('</dataValidations>');
  return out.toString();
}

/// [value] as a number in a formula. Throws [ArgumentError] when Excel would
/// change its digits.
String numberFormula(String value, String argument) {
  if (!XlsxNumber(value).fitsExcel) {
    throw ArgumentError.value(value, argument, 'too many digits for Excel');
  }
  return value;
}

/// Refuses bounds that are both missing or the wrong way round.
(String, String?, List<String>) _bounds(
  XlsxValidation validation,
  String type,
  String? low,
  String? high,
) {
  if (low != null && high != null) {
    if (double.parse(low) > double.parse(high)) {
      _refuse(validation, 'the first bound is past the second');
    }
    return (type, 'between', <String>[low, high]);
  }
  if (low != null) return (type, 'greaterThanOrEqual', <String>[low]);
  if (high != null) return (type, 'lessThanOrEqual', <String>[high]);
  return _refuse(validation, 'no bound');
}

String _day(DateTime day, String argument) =>
    excelSerial(day, withTime: false) ??
    (throw ArgumentError.value(day, argument, 'outside the dates Excel holds'));

String _list(XlsxListValidation validation) {
  final values = validation.values;
  final joined = values.join(',');
  if (values.isEmpty ||
      values.any((value) => value.isEmpty || value.contains(',')) ||
      joined.length > _maxList) {
    _refuse(validation, 'not a list of up to $_maxList characters');
  }
  return escapeXml('"${joined.replaceAll('"', '""')}"');
}

Never _refuse(XlsxValidation validation, String reason) =>
    throw ArgumentError.value(
      validation.range.reference,
      'validations',
      reason,
    );
