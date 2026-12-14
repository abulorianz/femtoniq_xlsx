part of 'xlsx_stream_writer.dart';

// Rows are gathered up to this many characters before they are compressed.
const int _chunk = 64 * 1024;

/// The sheet an [XlsxStreamWriter] is writing.
final class XlsxStreamSheet {
  XlsxStreamSheet._(
    this._writer,
    this._sheet,
    this._areas,
    this._extras,
    this._entry,
    String head,
  ) : _pending = StringBuffer('$xmlDeclaration$head');

  final XlsxStreamWriter _writer;
  final XlsxSheet _sheet;
  final List<CellArea> _areas;
  final SheetExtras _extras;
  final XlsxZipEntry _entry;
  final StringBuffer _pending;
  final Map<int, Map<int, int>> _covered = <int, Map<int, int>>{};
  var _rows = 0;
  var _finished = false;

  /// Writes the next row; `null` leaves a cell empty. [style] applies to the
  /// cells that have no style of their own.
  ///
  /// A row that throws is not written, and the sheet can go on.
  void addRow(List<XlsxCell?> cells, {XlsxStyle? style}) {
    if (_finished) throw StateError('the sheet is finished');
    if (_rows == maxRows) {
      throw ArgumentError.value(_rows + 1, 'rows', 'too many rows');
    }
    final rowStyle = style ?? const XlsxStyle();
    final styles = _writer._styles;
    // Kept apart until the row is written, so a refused row leaves no trace.
    final starting = <int, Map<int, int>>{};
    for (final area in _areas) {
      if (_rows < area.firstRow || _rows > area.lastRow) continue;
      checkCoveredRow(area, _rows, cells);
      if (_rows == area.firstRow) {
        coverMerge(starting, area, cells, rowStyle, styles);
      }
    }
    final merged = <int, int>{...?_covered[_rows], ...?starting[_rows]};
    _pending.write(rowXml(_rows, cells, rowStyle, merged, styles));
    for (final MapEntry(key: row, value: columns) in starting.entries) {
      (_covered[row] ??= <int, int>{}).addAll(columns);
    }
    _covered.remove(_rows);
    _rows++;
    if (cells.any((cell) => cell is XlsxFormula)) _writer._calculates = true;
    if (_pending.length >= _chunk) _flush();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    // Rows that a merge reaches below the last one added.
    for (final r in _covered.keys.toList()..sort()) {
      _pending.write(
        rowXml(r, const [], const XlsxStyle(), _covered[r], _writer._styles),
      );
    }
    _pending.write(worksheetTail(_sheet, _areas, _extras));
    _flush();
    _entry.close();
  }

  void _flush() {
    _entry.add(utf8.encode(_pending.toString()));
    _pending.clear();
  }
}
