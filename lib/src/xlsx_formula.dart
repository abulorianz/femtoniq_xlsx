import 'xlsx_limits.dart';

// What XML 1.0 cannot hold; removing it would change the formula.
final RegExp _notXml = RegExp(
  r'[\x00-\x08\x0B\x0C\x0E-\x1F\uD800-\uDFFF￾￿]',
  unicode: true,
);

/// [formula] escaped for XML. Throws [ArgumentError] when it is empty, starts
/// with `=`, is too long or holds a character XML cannot.
String formulaXml(String formula) {
  if (formula.isEmpty ||
      formula.startsWith('=') ||
      formula.length > maxFormula ||
      _notXml.hasMatch(formula)) {
    throw ArgumentError.value(formula, 'formula', 'not a formula Excel takes');
  }
  return formula
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}
