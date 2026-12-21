import '../xlsx_limits.dart' as excel;

/// How much a read may take in. The defaults are Excel's own limits, plus a
/// guard against a file made to unpack into far more than it holds (a "zip
/// bomb"), which Excel has no number for.
///
/// Pass smaller numbers for files you did not make, such as uploads:
///
/// ```dart
/// const XlsxReadLimits(
///   maxFileBytes: 32 * 1024 * 1024,
///   maxUnpackedBytes: 256 * 1024 * 1024,
///   maxRows: 10000,
/// );
/// ```
final class XlsxReadLimits {
  /// Throws [ArgumentError] for a limit below 1, a row or column limit
  /// above Excel's, or a ratio below 10.
  const XlsxReadLimits({
    this.maxFileBytes,
    this.maxUnpackedBytes,
    this.maxCompressionRatio = 200,
    this.maxRows = excelMaxRows,
    this.maxColumns = excelMaxColumns,
  });

  /// Excel's limit on rows in a sheet.
  static const int excelMaxRows = excel.maxRows;

  /// Excel's limit on columns in a sheet.
  static const int excelMaxColumns = excel.maxColumns;

  /// The size of the whole file. `null`: no limit.
  final int? maxFileBytes;

  /// The total of the parts that are unpacked for one read. `null`: no limit
  /// beyond [maxCompressionRatio].
  final int? maxUnpackedBytes;

  /// How many times its packed size a part may unpack to. Real workbooks
  /// stay far below 200; a zip bomb goes far above it. Parts that unpack to
  /// 1 MiB or less are not held to it.
  final int maxCompressionRatio;

  /// Rows in the sheet that is read, counted to its last filled row.
  final int maxRows;

  /// Columns in the sheet that is read, counted to its last filled column.
  final int maxColumns;

  /// Throws [ArgumentError] when a value is out of range.
  void check() {
    void positive(int? value, String name) {
      if (value != null && value < 1) {
        throw ArgumentError.value(value, name, 'must be at least 1');
      }
    }

    positive(maxFileBytes, 'maxFileBytes');
    positive(maxUnpackedBytes, 'maxUnpackedBytes');
    positive(maxRows, 'maxRows');
    positive(maxColumns, 'maxColumns');
    if (maxCompressionRatio < 10) {
      throw ArgumentError.value(
        maxCompressionRatio,
        'maxCompressionRatio',
        'must be at least 10',
      );
    }
    if (maxRows > excelMaxRows) {
      throw ArgumentError.value(maxRows, 'maxRows', 'above Excel\'s limit');
    }
    if (maxColumns > excelMaxColumns) {
      throw ArgumentError.value(
        maxColumns,
        'maxColumns',
        'above Excel\'s limit',
      );
    }
  }
}
