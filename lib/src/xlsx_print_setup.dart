/// Paper sizes, by the code Excel stores.
enum XlsxPaper {
  letter(1),
  legal(5),
  a3(8),
  a4(9),
  a5(11);

  const XlsxPaper(this.code);

  final int code;
}

/// Page margins in inches. The defaults are Excel's normal margins.
final class XlsxMargins {
  const XlsxMargins({
    this.left = 0.7,
    this.right = 0.7,
    this.top = 0.75,
    this.bottom = 0.75,
    this.header = 0.3,
    this.footer = 0.3,
  });

  final double left;
  final double right;
  final double top;
  final double bottom;
  final double header;
  final double footer;
}

/// How a sheet is printed.
final class XlsxPrintSetup {
  const XlsxPrintSetup({
    this.paper,
    this.landscape = false,
    this.fitToWidth = false,
    this.repeatRows = 0,
    this.margins = const XlsxMargins(),
  });

  /// Left to the printer when `null`.
  final XlsxPaper? paper;

  final bool landscape;

  /// Shrinks the columns onto one page wide, on as many pages as needed.
  final bool fitToWidth;

  /// The number of top rows printed again on every page.
  final int repeatRows;

  final XlsxMargins margins;
}
