/// Reads and writes Excel workbooks (Office Open XML, ECMA-376) on every
/// platform, with no native code.
///
/// Reading: the list of sheets, and the cells of a sheet as text, exact
/// decimal numbers, dates, booleans and errors, within limits that guard
/// against damaged and hostile files. See [decodeXlsxSheet].
///
/// Writing: sheets, text, exact decimal numbers, dates, styles,
/// number formats, formulas, merged cells, frozen panes, filters, print setup,
/// column widths, right-to-left, data validation, conditional formatting,
/// links, comments, sheet protection, pictures and charts. Large files can be
/// written row by row.
library;

export 'src/stream/xlsx_stream_writer.dart'
    show XlsxStreamSheet, XlsxStreamWriter;
export 'src/read/xlsx_decoder.dart'
    show
        XlsxSheetDetails,
        decodeXlsxCells,
        decodeXlsxSheet,
        listXlsxSheets,
        readXlsxRows,
        readXlsxSheetDetails;
export 'src/read/xlsx_read_limits.dart';
export 'src/read/xlsx_read_result.dart'
    show XlsxReadError, XlsxReadFailure, XlsxReadResult, XlsxReadSuccess;
export 'src/read/xlsx_value.dart';
export 'src/xlsx_cell.dart';
export 'src/xlsx_chart.dart';
export 'src/xlsx_comment.dart';
export 'src/xlsx_conditional_format.dart';
export 'src/xlsx_encoder.dart' show encodeXlsx;
export 'src/xlsx_format.dart';
export 'src/xlsx_hyperlink.dart';
export 'src/xlsx_image.dart';
export 'src/xlsx_print_setup.dart';
export 'src/xlsx_protection.dart';
export 'src/xlsx_range.dart' show XlsxRange;
export 'src/xlsx_sheet.dart';
export 'src/xlsx_style.dart';
export 'src/xlsx_validation.dart';
