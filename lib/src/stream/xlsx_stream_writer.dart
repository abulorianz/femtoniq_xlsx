import 'dart:async' show StreamSink;
import 'dart:convert' show utf8;
import 'dart:typed_data' show Uint8List;

import '../xlsx_cell.dart';
import '../xlsx_chart.dart';
import '../xlsx_columns.dart';
import '../xlsx_comment.dart';
import '../xlsx_conditional_format.dart';
import '../xlsx_extras.dart';
import '../xlsx_hyperlink.dart';
import '../xlsx_image.dart';
import '../xlsx_limits.dart';
import '../xlsx_merges.dart';
import '../xlsx_package.dart';
import '../xlsx_page.dart';
import '../xlsx_print_setup.dart';
import '../xlsx_protection.dart';
import '../xlsx_range.dart';
import '../xlsx_sheet.dart';
import '../xlsx_style.dart';
import '../xlsx_style_sheet.dart';
import '../xlsx_validation.dart';
import '../xlsx_workbook.dart';
import '../xlsx_worksheet.dart';
import 'xlsx_zip.dart';

part 'xlsx_stream_sheet.dart';

/// Writes an `.xlsx` file row by row, for workbooks too large to build in
/// memory with `encodeXlsx`.
///
/// Sheets are written one after the other, and rows from the top down. With
/// `dart:io` the rows are compressed and passed on as they are added; without
/// it, as on the web, each sheet is kept in memory until it is finished.
final class XlsxStreamWriter {
  /// [_sink] receives the bytes of the file, and [close] closes it. An
  /// `IOSink` keeps what it is given until it can write it, so call its
  /// `flush` now and then while adding many rows.
  XlsxStreamWriter(this._sink);

  final Sink<List<int>> _sink;
  final XlsxStyleSheet _styles = XlsxStyleSheet();
  final List<XlsxSheet> _sheets = <XlsxSheet>[];
  final Set<String> _names = <String>{};
  // The parts beside the worksheets, written at the end.
  final Map<String, String> _parts = <String, String>{};
  final Map<String, Uint8List> _media = <String, Uint8List>{};
  late final XlsxZip _zip = XlsxZip(_sink.add);
  XlsxStreamSheet? _current;
  var _calculates = false;
  var _closed = false;

  /// Finishes the sheet before, if any, and starts the next one. The
  /// parameters mean what they do on [XlsxSheet].
  XlsxStreamSheet addSheet(
    String name, {
    List<int> columnWidths = const <int>[],
    bool rightToLeft = false,
    List<XlsxRange> merges = const <XlsxRange>[],
    int freezeRows = 0,
    int freezeColumns = 0,
    XlsxRange? filter,
    XlsxPrintSetup? printSetup,
    List<XlsxValidation> validations = const <XlsxValidation>[],
    List<XlsxConditionalFormat> conditionalFormats =
        const <XlsxConditionalFormat>[],
    List<XlsxHyperlink> links = const <XlsxHyperlink>[],
    List<XlsxComment> comments = const <XlsxComment>[],
    XlsxProtection? protection,
    List<XlsxImage> images = const <XlsxImage>[],
    List<XlsxChart> charts = const <XlsxChart>[],
  }) {
    _checkOpen();
    final sheet = XlsxSheet(
      name: name,
      rows: const [],
      columnWidths: columnWidths,
      rightToLeft: rightToLeft,
      merges: merges,
      freezeRows: freezeRows,
      freezeColumns: freezeColumns,
      filter: filter,
      printSetup: printSetup,
      validations: validations,
      conditionalFormats: conditionalFormats,
      links: links,
      comments: comments,
      protection: protection,
      images: images,
      charts: charts,
    );
    // Everything is checked before a byte of this sheet is written.
    final areas = mergedAreas(merges, const []);
    final extras = SheetExtras.of(sheet, _sheets, _styles);
    final head = worksheetHead(
      sheet,
      columnsXml(sheet, areas, (_) => const XlsxStyle()),
      extras,
    );
    if (filter != null) areaOf(filter);
    if (printSetup != null) {
      pageXml(printSetup);
      checkRepeatRows(printSetup.repeatRows);
    }
    checkSheetName(name, _names);
    _current?._finish();
    _sheets.add(sheet);
    final entry = _zip.open(worksheetPath(_sheets.length));
    _parts.addAll(extras.parts);
    _media.addAll(extras.media);
    return _current = XlsxStreamSheet._(
      this,
      sheet,
      areas,
      extras,
      entry,
      head,
    );
  }

  /// Writes the rest of the file, then closes the sink.
  Future<void> close() async {
    _checkOpen();
    if (_sheets.isEmpty) {
      throw StateError('a workbook needs a sheet');
    }
    _closed = true;
    _current?._finish();
    void write(String path, String content) => _zip.open(path)
      ..add(utf8.encode(content))
      ..close();
    _parts.forEach(write);
    _media.forEach(
      (path, bytes) => _zip.open(path)
        ..add(bytes)
        ..close(),
    );
    packageParts(
      _sheets,
      _styles,
      calculates: _calculates,
    ).forEach((path, content) => write(path, '$xmlDeclaration$content'));
    _zip.finish();
    final sink = _sink;
    if (sink is StreamSink<List<int>>) {
      await sink.close();
    } else {
      sink.close();
    }
  }

  void _checkOpen() {
    if (_closed) throw StateError('the writer is closed');
  }
}
