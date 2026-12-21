/// Why a file could not be read. The names are fixed: compare them, and
/// show your own message for each.
enum XlsxReadError {
  /// Not a zip file, or a zip without an Excel workbook in it.
  notXlsx,

  /// An old `.xls` file, or an `.xlsx` saved with a password. Both are
  /// stored in a format this package does not open.
  legacyOrEncrypted,

  /// A workbook that is cut short or broken inside: a bad zip entry, a
  /// checksum that does not match, XML that does not close, or a reference
  /// to a part that is missing.
  damaged,

  /// A valid file that uses something this package does not read, such as
  /// ZIP64, a compression other than deflate, XML that is not UTF-8, or a
  /// chart sheet asked for as a worksheet.
  unsupported,

  /// Larger than [XlsxReadLimits] allows: the file, an unpacked part, or the
  /// whole unpacked workbook, or a part that unpacks too far for its size.
  tooLarge,

  /// More rows than [XlsxReadLimits.maxRows].
  tooManyRows,

  /// More columns than [XlsxReadLimits.maxColumns].
  tooManyColumns,

  /// No sheet with the index or name that was asked for.
  sheetNotFound,
}

/// The outcome of a read: [XlsxReadSuccess] or [XlsxReadFailure].
///
/// A damaged or hostile file never throws; it gives a failure. Only a wrong
/// argument, such as a negative limit, throws an [ArgumentError].
sealed class XlsxReadResult<T> {
  const XlsxReadResult();
}

final class XlsxReadSuccess<T> extends XlsxReadResult<T> {
  const XlsxReadSuccess(this.value);

  final T value;
}

final class XlsxReadFailure<T> extends XlsxReadResult<T> {
  const XlsxReadFailure(this.error, [this.detail]);

  final XlsxReadError error;

  /// A short English note for logs, such as the part that failed. Not for
  /// the user's screen, and not stable between versions.
  final String? detail;

  @override
  String toString() => detail == null
      ? 'XlsxReadFailure(${error.name})'
      : 'XlsxReadFailure(${error.name}: $detail)';
}

/// Raised inside the reader and turned into an [XlsxReadFailure] at the
/// public functions. Never leaves the package.
final class ReadFailure implements Exception {
  const ReadFailure(this.error, [this.detail]);

  final XlsxReadError error;
  final String? detail;
}
