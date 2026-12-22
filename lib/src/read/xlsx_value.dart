import '../xlsx_style.dart';
import 'xlsx_read_result.dart' show XlsxReadError;

/// A value read from a cell. An empty cell is `null`, not a value.
///
/// A formula cell gives the result that was saved with the file, as the
/// matching type. A file that was never opened in a spreadsheet program may
/// hold no result; such a cell reads as empty.
sealed class XlsxValue {
  const XlsxValue();
}

final class XlsxTextValue extends XlsxValue {
  const XlsxTextValue(this.value);

  final String value;

  @override
  bool operator ==(Object other) =>
      other is XlsxTextValue && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'XlsxTextValue($value)';
}

/// A number as plain decimal text, such as `-1250` or `0.75`, never in
/// exponent form, so money does not pass through a `double` here.
///
/// Excel keeps numbers as doubles and shows 15 significant digits. [value]
/// is rounded the same way, so `0.30000000000000004` reads as `0.3`.
/// [raw] is the text as stored in the file.
final class XlsxNumberValue extends XlsxValue {
  const XlsxNumberValue(this.value, this.raw);

  final String value;
  final String raw;

  @override
  bool operator ==(Object other) =>
      other is XlsxNumberValue && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'XlsxNumberValue($value)';
}

/// A calendar day: a number with a date format and no time in it.
///
/// [value] is in UTC at midnight; read its year, month and day.
final class XlsxDateValue extends XlsxValue {
  const XlsxDateValue(this.value);

  final DateTime value;

  @override
  bool operator ==(Object other) =>
      other is XlsxDateValue && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'XlsxDateValue($value)';
}

/// A day and time of day, to the millisecond, as it reads on a clock.
///
/// A file holds no time zone. [value] is in UTC only so that its fields are
/// exactly those of the file; do not convert it with `toLocal()`.
final class XlsxDateTimeValue extends XlsxValue {
  const XlsxDateTimeValue(this.value);

  final DateTime value;

  @override
  bool operator ==(Object other) =>
      other is XlsxDateTimeValue && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'XlsxDateTimeValue($value)';
}

final class XlsxBoolValue extends XlsxValue {
  const XlsxBoolValue(this.value);

  final bool value;

  @override
  bool operator ==(Object other) =>
      other is XlsxBoolValue && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'XlsxBoolValue($value)';
}

/// An error that a formula gave, such as `#DIV/0!` or `#N/A`.
final class XlsxErrorValue extends XlsxValue {
  const XlsxErrorValue(this.code);

  final String code;

  @override
  bool operator ==(Object other) =>
      other is XlsxErrorValue && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => 'XlsxErrorValue($code)';
}

/// A sheet as listed in a workbook, in the order of its tabs.
final class XlsxSheetInfo {
  const XlsxSheetInfo({
    required this.name,
    required this.isHidden,
    required this.isWorksheet,
  });

  final String name;

  /// Hidden or very hidden in the workbook.
  final bool isHidden;

  /// `false` for a chart sheet or another kind that holds no cells.
  final bool isWorksheet;

  @override
  String toString() => 'XlsxSheetInfo($name)';
}

/// The cells of one worksheet.
final class XlsxSheetData {
  const XlsxSheetData({required this.name, required this.rows});

  final String name;

  /// Row by row from the first row of the sheet, `rows[0]` being row 1.
  /// Each row runs from column A to its last filled cell; an empty cell is
  /// `null`, and an empty row is an empty list. Rows after the last filled
  /// row are left out.
  final List<List<XlsxValue?>> rows;

  /// The value at [row] and [column], counted from 0, or `null`.
  XlsxValue? valueAt(int row, int column) {
    if (row < 0 || row >= rows.length || column < 0) return null;
    final cells = rows[row];
    return column < cells.length ? cells[column] : null;
  }
}

/// One row of a worksheet that holds at least one value.
final class XlsxRow {
  const XlsxRow({required this.index, required this.cells});

  /// The row's position in the sheet, counted from 0: row 1 is 0.
  final int index;

  /// From column A to the row's last filled cell; an empty cell is `null`.
  final List<XlsxValue?> cells;

  /// The value at [column], counted from 0, or `null`.
  XlsxValue? valueAt(int column) =>
      column >= 0 && column < cells.length ? cells[column] : null;

  @override
  String toString() => 'XlsxRow($index, $cells)';
}

/// An item of `readXlsxRows`: [XlsxRowRead] for a row, or [XlsxRowsFailed],
/// which comes last, when the file cannot be read to its end.
sealed class XlsxRowResult {
  const XlsxRowResult();
}

final class XlsxRowRead extends XlsxRowResult {
  const XlsxRowRead(this.row);

  final XlsxRow row;
}

/// Why reading stopped. Nothing follows it.
final class XlsxRowsFailed extends XlsxRowResult {
  const XlsxRowsFailed(this.error, [this.detail]);

  final XlsxReadError error;

  /// A short English note for logs, such as the part that failed. Not for
  /// the user's screen, and not stable between versions.
  final String? detail;

  @override
  String toString() => detail == null
      ? 'XlsxRowsFailed(${error.name})'
      : 'XlsxRowsFailed(${error.name}: $detail)';
}

/// A cell read with its value and its style, by `decodeXlsxCells`.
final class XlsxReadCell {
  const XlsxReadCell({this.value, this.style});

  /// `null` for a cell that has a style and no value.
  final XlsxValue? value;

  /// `null` for the default look.
  final XlsxStyle? style;

  @override
  bool operator ==(Object other) =>
      other is XlsxReadCell && other.value == value && other.style == style;

  @override
  int get hashCode => Object.hash(value, style);

  @override
  String toString() =>
      'XlsxReadCell($value, ${style == null ? '-' : 'styled'})';
}

/// The cells of one worksheet, each with its value and its style.
final class XlsxCellSheet {
  const XlsxCellSheet({required this.name, required this.rows});

  final String name;

  /// Row by row from row 1, as in `XlsxSheetData.rows`. A cell with neither
  /// a value nor a style is `null`; a row with neither runs empty.
  final List<List<XlsxReadCell?>> rows;

  /// The cell at [row] and [column], counted from 0, or `null`.
  XlsxReadCell? cellAt(int row, int column) {
    if (row < 0 || row >= rows.length || column < 0) return null;
    final cells = rows[row];
    return column < cells.length ? cells[column] : null;
  }
}
