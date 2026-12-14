import 'xlsx_cell.dart';
import 'xlsx_chart.dart';
import 'xlsx_comment.dart';
import 'xlsx_conditional_format.dart';
import 'xlsx_hyperlink.dart';
import 'xlsx_image.dart';
import 'xlsx_print_setup.dart';
import 'xlsx_protection.dart';
import 'xlsx_range.dart';
import 'xlsx_style.dart';
import 'xlsx_validation.dart';

/// One sheet of a workbook.
final class XlsxSheet {
  const XlsxSheet({
    required this.name,
    required this.rows,
    this.rowStyles = const <int, XlsxStyle>{},
    @Deprecated('Use rowStyles. It will be removed in 1.0.0.')
    this.boldRows = const <int>{},
    this.columnWidths = const <int>[],
    this.rightToLeft = false,
    this.merges = const <XlsxRange>[],
    this.freezeRows = 0,
    this.freezeColumns = 0,
    this.filter,
    this.printSetup,
    this.autoWidth = false,
    this.validations = const <XlsxValidation>[],
    this.conditionalFormats = const <XlsxConditionalFormat>[],
    this.links = const <XlsxHyperlink>[],
    this.comments = const <XlsxComment>[],
    this.protection,
    this.images = const <XlsxImage>[],
    this.charts = const <XlsxChart>[],
  });

  /// 1 to 31 characters, none of `[]:*?/\`, unique in the workbook. It cannot
  /// start or end with `'`, and `History` is reserved by Excel.
  final String name;

  /// The cells from the first row down; `null` leaves a cell empty.
  final List<List<XlsxCell?>> rows;

  /// The style of whole rows, by index in [rows]. It applies to the cells that
  /// are not `null` and have no style of their own.
  final Map<int, XlsxStyle> rowStyles;

  /// The indexes in [rows] written in bold. A row in [rowStyles] ignores this.
  @Deprecated('Use rowStyles. It will be removed in 1.0.0.')
  final Set<int> boldRows;

  /// Widths in characters (0 to 255), from the first column.
  final List<int> columnWidths;

  /// Column A on the right, for right-to-left languages such as Arabic.
  final bool rightToLeft;

  /// Cells shown as one. Only the first cell of a range holds a value, and its
  /// style covers the whole range.
  final List<XlsxRange> merges;

  /// The number of top rows that stay in place while scrolling.
  final int freezeRows;

  /// The number of first columns that stay in place while scrolling.
  final int freezeColumns;

  /// The range with filter buttons on its first row, header included.
  final XlsxRange? filter;

  final XlsxPrintSetup? printSetup;

  /// Estimates a width for each column without one in [columnWidths]. It
  /// counts characters, so it is close but not exact.
  final bool autoWidth;

  /// What may be typed in ranges of cells; they cannot overlap.
  final List<XlsxValidation> validations;

  /// Colors that follow the values.
  final List<XlsxConditionalFormat> conditionalFormats;

  /// One link per cell at most.
  final List<XlsxHyperlink> links;

  /// One comment per cell at most.
  final List<XlsxComment> comments;

  /// Stops editing the sheet when given.
  final XlsxProtection? protection;

  /// Pictures laid over the cells.
  final List<XlsxImage> images;

  /// Charts laid over the cells.
  final List<XlsxChart> charts;
}
