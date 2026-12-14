import 'xlsx_print_setup.dart';

/// The `pageMargins` and `pageSetup` elements for [setup].
String pageXml(XlsxPrintSetup setup) {
  final margins = setup.margins;
  String inches(double value) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(value, 'margins', 'not zero or more');
    }
    // The same text on the VM and the web.
    return value == value.truncateToDouble() ? '${value.toInt()}' : '$value';
  }

  final paper = setup.paper;
  return '<pageMargins left="${inches(margins.left)}" '
      'right="${inches(margins.right)}" top="${inches(margins.top)}" '
      'bottom="${inches(margins.bottom)}" header="${inches(margins.header)}" '
      'footer="${inches(margins.footer)}"/>'
      '<pageSetup${paper == null ? '' : ' paperSize="${paper.code}"'}'
      ' orientation="${setup.landscape ? 'landscape' : 'portrait'}"'
      '${setup.fitToWidth ? ' fitToWidth="1" fitToHeight="0"' : ''}/>';
}
