import 'dart:typed_data' show Uint8List;

import '../xlsx_comment.dart';
import '../xlsx_range.dart';
import '../xlsx_style.dart';
import 'xlsx_date_reading.dart';
import 'xlsx_details_reading.dart';
import 'xlsx_number_text.dart';
import 'xlsx_read_limits.dart';
import 'xlsx_read_result.dart';
import 'xlsx_value.dart';
import 'xlsx_xml_reader.dart';
import 'xlsx_zip_reader.dart';

/// The sheets of the workbook in [bytes], in the order of their tabs.
///
/// Only the parts that list the sheets are unpacked. The function is
/// synchronous and keeps no state, so it can run in an isolate:
/// `Isolate.run(() => listXlsxSheets(bytes))`.
XlsxReadResult<List<XlsxSheetInfo>> listXlsxSheets(
  Uint8List bytes, {
  XlsxReadLimits limits = const XlsxReadLimits(),
}) {
  limits.check();
  return _guard(() {
    final book = _Book.open(bytes, limits);
    return <XlsxSheetInfo>[
      for (final sheet in book.sheets)
        XlsxSheetInfo(
          name: sheet.name,
          isHidden: sheet.isHidden,
          isWorksheet: sheet.isWorksheet,
        ),
    ];
  });
}

/// The cells of one sheet of the workbook in [bytes]: the sheet at [index]
/// among the tabs, counted from 0, or the sheet called [name]. With neither,
/// the first sheet.
///
/// Throws [ArgumentError] when both are given, [index] is negative, or a
/// limit is out of range. Every problem with the file itself is an
/// [XlsxReadFailure]. Like [listXlsxSheets] it can run in an isolate.
XlsxReadResult<XlsxSheetData> decodeXlsxSheet(
  Uint8List bytes, {
  int? index,
  String? name,
  XlsxReadLimits limits = const XlsxReadLimits(),
}) {
  if (index != null && name != null) {
    throw ArgumentError('Give index or name, not both');
  }
  if (index != null && index < 0) {
    throw ArgumentError.value(index, 'index', 'must not be negative');
  }
  limits.check();
  return _guard(() {
    final book = _Book.open(bytes, limits);
    final sheet = book.find(index, name);
    final reader = book.openSheet(sheet);
    final rows = <List<XlsxValue?>>[];
    for (var row = reader.next(); row != null; row = reader.next()) {
      while (rows.length <= row.index) {
        rows.add(<XlsxValue?>[]);
      }
      final cells = rows[row.index];
      if (cells.isEmpty) {
        rows[row.index] = row.cells;
        continue;
      }
      // The same row again, in a file that splits it: merge the cells.
      for (var column = 0; column < row.cells.length; column++) {
        final value = row.cells[column];
        if (value == null) continue;
        while (cells.length <= column) {
          cells.add(null);
        }
        cells[column] = value;
      }
    }
    return XlsxSheetData(name: sheet.name, rows: rows);
  });
}

/// The rows of one sheet of the workbook in [bytes], one at a time, top to
/// bottom as the file holds them: the sheet at [index] among the tabs,
/// counted from 0, or the sheet called [name]. With neither, the first
/// sheet.
///
/// Each item is an [XlsxRowRead] for a row that holds at least one value,
/// or, last, one [XlsxRowsFailed] when the file is damaged, hostile or over
/// a limit. Rows given before a failure came from the file as it was read;
/// the failure can still be about the file as a whole, such as a checksum
/// at the end of the sheet. Empty rows are left out, so read the row's
/// position from [XlsxRow.index].
///
/// The sheet is unpacked a piece at a time, so its rows are never all in
/// memory, and neither is its XML. The shared text of the workbook is held
/// in memory while the rows are read. Each pass over the result reads the
/// file again.
///
/// Throws [ArgumentError] at once, before any reading, when both [index]
/// and [name] are given, [index] is negative, or a limit is out of range.
Iterable<XlsxRowResult> readXlsxRows(
  Uint8List bytes, {
  int? index,
  String? name,
  XlsxReadLimits limits = const XlsxReadLimits(),
}) {
  if (index != null && name != null) {
    throw ArgumentError('Give index or name, not both');
  }
  if (index != null && index < 0) {
    throw ArgumentError.value(index, 'index', 'must not be negative');
  }
  limits.check();
  return _rows(bytes, index, name, limits);
}

Iterable<XlsxRowResult> _rows(
  Uint8List bytes,
  int? index,
  String? name,
  XlsxReadLimits limits,
) sync* {
  final opened = _guard(() {
    final book = _Book.open(bytes, limits);
    return book.openSheet(book.find(index, name));
  });
  final _SheetReader reader;
  switch (opened) {
    case XlsxReadFailure(:final error, :final detail):
      yield XlsxRowsFailed(error, detail);
      return;
    case XlsxReadSuccess(:final value):
      reader = value;
  }
  while (true) {
    final step = _guard(reader.next);
    switch (step) {
      case XlsxReadFailure(:final error, :final detail):
        yield XlsxRowsFailed(error, detail);
        return;
      case XlsxReadSuccess(:final value):
        if (value == null) return;
        yield XlsxRowRead(value);
    }
  }
}

/// The cells of one sheet of the workbook in [bytes], each with its value
/// and its style, chosen as in [decodeXlsxSheet]. It reads what
/// [decodeXlsxSheet] and [readXlsxSheetDetails] read together, in one pass
/// over the sheet; neither of them changes.
///
/// A cell with a style and no value is kept, so a filled but empty cell is
/// there. The styles have the limits written on [readXlsxSheetDetails].
///
/// Throws [ArgumentError] when both [index] and [name] are given, [index]
/// is negative, or a limit is out of range.
XlsxReadResult<XlsxCellSheet> decodeXlsxCells(
  Uint8List bytes, {
  int? index,
  String? name,
  XlsxReadLimits limits = const XlsxReadLimits(),
}) {
  if (index != null && name != null) {
    throw ArgumentError('Give index or name, not both');
  }
  if (index != null && index < 0) {
    throw ArgumentError.value(index, 'index', 'must not be negative');
  }
  limits.check();
  return _guard(() {
    final book = _Book.open(bytes, limits);
    final sheet = book.find(index, name);
    final reader = book.openSheet(sheet, book.formatStyles());
    final rows = <List<XlsxReadCell?>>[];
    for (var row = reader.next(); row != null; row = reader.next()) {
      while (rows.length <= row.index) {
        rows.add(<XlsxReadCell?>[]);
      }
      final cells = rows[row.index];
      final styles = reader.lastStyles;
      final width = row.cells.length > styles.length
          ? row.cells.length
          : styles.length;
      for (var column = 0; column < width; column++) {
        final value = column < row.cells.length ? row.cells[column] : null;
        final style = column < styles.length ? styles[column] : null;
        if (value == null && style == null) continue;
        while (cells.length <= column) {
          cells.add(null);
        }
        cells[column] = XlsxReadCell(value: value, style: style);
      }
    }
    return XlsxCellSheet(name: sheet.name, rows: rows);
  });
}

/// The merged cells, notes and cell styles of one sheet of the workbook in
/// [bytes], chosen as in [decodeXlsxSheet]. They are given in the types the
/// writer takes, so a sheet can be written again in the same shape. The
/// values are read with [decodeXlsxSheet] or [readXlsxRows].
///
/// Only the styles of cells are read, not those of whole rows or columns.
/// Colors are read when the file gives them as RGB; theme and indexed
/// colors read as `null`. Borders keep one color, the first one given.
///
/// Throws [ArgumentError] when both [index] and [name] are given, [index]
/// is negative, or a limit is out of range.
XlsxReadResult<XlsxSheetDetails> readXlsxSheetDetails(
  Uint8List bytes, {
  int? index,
  String? name,
  XlsxReadLimits limits = const XlsxReadLimits(),
}) {
  if (index != null && name != null) {
    throw ArgumentError('Give index or name, not both');
  }
  if (index != null && index < 0) {
    throw ArgumentError.value(index, 'index', 'must not be negative');
  }
  limits.check();
  return _guard(() {
    final book = _Book.open(bytes, limits);
    return book.readDetails(book.find(index, name));
  });
}

XlsxReadResult<T> _guard<T>(T Function() read) {
  try {
    return XlsxReadSuccess<T>(read());
  } on ReadFailure catch (failure) {
    return XlsxReadFailure<T>(failure.error, failure.detail);
  } on RangeError catch (error) {
    // Offsets that point outside the file.
    return XlsxReadFailure<T>(XlsxReadError.damaged, '$error');
  } on FormatException catch (error) {
    return XlsxReadFailure<T>(XlsxReadError.damaged, error.message);
  }
}

const String _officeDocument = '/officeDocument';
const String _worksheet = '/worksheet';
const String _styles = '/styles';
const String _sharedStrings = '/sharedStrings';
const String _comments = '/comments';

final class _SheetEntry {
  _SheetEntry(this.name, this.isHidden, this.isWorksheet, this.path);

  final String name;
  final bool isHidden;
  final bool isWorksheet;
  final String path;
}

typedef _Relationship = ({String type, String path});

/// A workbook opened as far as its list of sheets.
final class _Book {
  _Book._(this._zip, this._limits, this.sheets, this._date1904, this._rels);

  factory _Book.open(Uint8List bytes, XlsxReadLimits limits) {
    final zip = XlsxZipReader(bytes, limits);
    final root = _relationships(zip, '', '_rels/.rels', required: false);
    final document = root.values
        .where((r) => r.type.endsWith(_officeDocument))
        .firstOrNull;
    final workbookPath = document?.path ?? 'xl/workbook.xml';
    final workbook = zip.read(workbookPath);
    if (workbook == null) {
      throw const ReadFailure(XlsxReadError.notXlsx, 'no workbook');
    }
    final folder = _folderOf(workbookPath);
    final rels = _relationships(
      zip,
      folder,
      '${folder}_rels/${_fileOf(workbookPath)}.rels',
      required: true,
    );

    final xml = XlsxXmlReader(workbook, workbookPath);
    final sheets = <_SheetEntry>[];
    var date1904 = false;
    var first = true;
    while (true) {
      final event = xml.next();
      if (event == XmlEvent.done) break;
      if (event != XmlEvent.start) continue;
      if (first) {
        first = false;
        if (xml.name != 'workbook') {
          throw const ReadFailure(XlsxReadError.notXlsx, 'not a workbook');
        }
        continue;
      }
      if (xml.name == 'workbookPr') {
        final value = xml.attribute('date1904');
        date1904 = value == '1' || value == 'true';
      } else if (xml.name == 'sheet') {
        final name = xml.attribute('name');
        final id = xml.attribute('id');
        final rel = id == null ? null : rels[id];
        if (name == null || rel == null) {
          throw ReadFailure(XlsxReadError.damaged, 'sheet ${name ?? ''}');
        }
        final state = xml.attribute('state');
        sheets.add(
          _SheetEntry(
            name,
            state == 'hidden' || state == 'veryHidden',
            rel.type.endsWith(_worksheet),
            rel.path,
          ),
        );
      }
    }
    return _Book._(zip, limits, sheets, date1904, rels);
  }

  final XlsxZipReader _zip;
  final XlsxReadLimits _limits;
  final List<_SheetEntry> sheets;
  final bool _date1904;
  final Map<String, _Relationship> _rels;

  /// The worksheet at [index], or called [name]; the first with neither.
  _SheetEntry find(int? index, String? name) {
    final _SheetEntry? sheet;
    if (name != null) {
      sheet = sheets.where((s) => s.name == name).firstOrNull;
    } else {
      final at = index ?? 0;
      sheet = at < sheets.length ? sheets[at] : null;
    }
    if (sheet == null) {
      throw ReadFailure(XlsxReadError.sheetNotFound, name ?? 'index $index');
    }
    if (!sheet.isWorksheet) {
      throw ReadFailure(
        XlsxReadError.unsupported,
        '${sheet.name} has no cells',
      );
    }
    return sheet;
  }

  XlsxSheetDetails readDetails(_SheetEntry sheet) {
    final styles = formatStyles();

    final folder = _folderOf(sheet.path);
    final rels = _relationships(
      _zip,
      folder,
      '${folder}_rels/${_fileOf(sheet.path)}.rels',
      required: false,
    );
    final commentsPath = rels.values
        .where((r) => r.type.endsWith(_comments))
        .firstOrNull
        ?.path;
    var comments = const <XlsxComment>[];
    if (commentsPath != null) {
      final bytes = _zip.read(commentsPath);
      if (bytes == null) {
        throw ReadFailure(XlsxReadError.damaged, 'missing $commentsPath');
      }
      comments = readComments(XlsxXmlReader(bytes, commentsPath), _richText);
    }

    final pieces = _zip.pieces(sheet.path);
    if (pieces == null) {
      throw ReadFailure(XlsxReadError.damaged, 'missing ${sheet.path}');
    }
    final xml = XlsxXmlReader.pieces(pieces.next, sheet.path);
    final merges = <XlsxRange>[];
    final cellStyles = <int, Map<int, int>>{};
    var row = -1;
    var column = -1;
    var seenRoot = false;
    while (true) {
      final event = xml.next();
      if (event == XmlEvent.done) break;
      if (event != XmlEvent.start) continue;
      if (!seenRoot) {
        seenRoot = true;
        if (xml.name != 'worksheet') {
          throw ReadFailure(
            XlsxReadError.damaged,
            '${xml.part}: not a worksheet',
          );
        }
        continue;
      }
      switch (xml.name) {
        case 'row':
          final r = int.tryParse(xml.attribute('r') ?? '');
          row = r == null ? row + 1 : r - 1;
          column = -1;
        case 'c':
          final reference = xml.attribute('r');
          if (reference == null) {
            column++;
            if (row < 0) row = 0;
          } else {
            final match = _cellReference.firstMatch(reference);
            if (match == null) {
              throw ReadFailure(XlsxReadError.damaged, 'cell $reference');
            }
            column = _SheetReader._columnIndex(match.group(1)!);
            row = int.parse(match.group(2)!) - 1;
          }
          if (row < 0) throw const ReadFailure(XlsxReadError.damaged, 'row 0');
          final style = int.tryParse(xml.attribute('s') ?? '') ?? 0;
          if (style > 0 && style < styles.length && styles[style] != null) {
            if (row >= _limits.maxRows) {
              throw ReadFailure(XlsxReadError.tooManyRows, 'row ${row + 1}');
            }
            if (column >= _limits.maxColumns) {
              throw ReadFailure(
                XlsxReadError.tooManyColumns,
                'column ${column + 1}',
              );
            }
            (cellStyles[row] ??= <int, int>{})[column] = style;
          }
          xml.skipElement();
        case 'mergeCell':
          final reference = xml.attribute('ref') ?? '';
          final range = XlsxRange(reference);
          try {
            areaOf(range);
          } on ArgumentError {
            throw ReadFailure(XlsxReadError.damaged, 'merge $reference');
          }
          merges.add(range);
        case 'sheetData' || 'mergeCells':
          break;
        default:
          if (xml.depth > 1) xml.skipElement();
      }
    }
    return XlsxSheetDetails._(
      name: sheet.name,
      merges: merges,
      comments: comments,
      styles: styles,
      cellStyles: cellStyles,
    );
  }

  /// The style of each cell format of the workbook.
  List<XlsxStyle?> formatStyles() {
    final bytes = _part(_styles);
    return bytes == null
        ? const <XlsxStyle?>[]
        : readCellStyles(XlsxXmlReader(bytes, _pathOf(_styles)!));
  }

  /// A reader of the rows of [sheet], which unpacks it a piece at a time.
  /// With [styles], cells with a style count too, and their styles are kept.
  _SheetReader openSheet(_SheetEntry sheet, [List<XlsxStyle?>? styles]) {
    final kinds = _numberKinds();
    final strings = _sharedStringList();
    final pieces = _zip.pieces(sheet.path);
    if (pieces == null) {
      throw ReadFailure(XlsxReadError.damaged, 'missing ${sheet.path}');
    }
    return _SheetReader(
      XlsxXmlReader.pieces(pieces.next, sheet.path),
      strings,
      kinds,
      _date1904,
      _limits,
      styles,
    );
  }

  String? _pathOf(String typeEnding) =>
      _rels.values.where((r) => r.type.endsWith(typeEnding)).firstOrNull?.path;

  Uint8List? _part(String typeEnding) {
    final path = _pathOf(typeEnding);
    if (path == null) return null;
    final bytes = _zip.read(path);
    if (bytes == null) {
      throw ReadFailure(XlsxReadError.damaged, 'missing $path');
    }
    return bytes;
  }

  /// The kind of number each cell style shows, by its index.
  List<NumberKind> _numberKinds() {
    final bytes = _part(_styles);
    if (bytes == null) return const <NumberKind>[];
    final xml = XlsxXmlReader(bytes, _pathOf(_styles)!);
    final custom = <int, NumberKind>{};
    final kinds = <NumberKind>[];
    var inCellXfs = false;
    while (true) {
      final event = xml.next();
      if (event == XmlEvent.done) return kinds;
      if (event == XmlEvent.end && xml.name == 'cellXfs') inCellXfs = false;
      if (event != XmlEvent.start) continue;
      switch (xml.name) {
        case 'numFmt':
          final id = int.tryParse(xml.attribute('numFmtId') ?? '');
          final code = xml.attribute('formatCode');
          if (id != null && code != null) custom[id] = customKind(code);
        case 'cellXfs':
          inCellXfs = true;
        case 'xf' when inCellXfs:
          final id = int.tryParse(xml.attribute('numFmtId') ?? '0') ?? 0;
          kinds.add(custom[id] ?? builtInKind(id));
          xml.skipElement();
      }
    }
  }

  List<String> _sharedStringList() {
    final bytes = _part(_sharedStrings);
    if (bytes == null) return const <String>[];
    final xml = XlsxXmlReader(bytes, _pathOf(_sharedStrings)!);
    final strings = <String>[];
    while (true) {
      final event = xml.next();
      if (event == XmlEvent.done) return strings;
      if (event == XmlEvent.start && xml.name == 'si') {
        strings.add(_richText(xml));
      }
    }
  }

  static Map<String, _Relationship> _relationships(
    XlsxZipReader zip,
    String folder,
    String path, {
    required bool required,
  }) {
    final bytes = zip.read(path);
    if (bytes == null) {
      if (required) throw ReadFailure(XlsxReadError.damaged, 'missing $path');
      return const <String, _Relationship>{};
    }
    final xml = XlsxXmlReader(bytes, path);
    final relationships = <String, _Relationship>{};
    while (true) {
      final event = xml.next();
      if (event == XmlEvent.done) return relationships;
      if (event != XmlEvent.start || xml.name != 'Relationship') continue;
      final id = xml.attribute('Id');
      final type = xml.attribute('Type');
      final target = xml.attribute('Target');
      if (id == null || type == null || target == null) {
        throw ReadFailure(XlsxReadError.damaged, path);
      }
      if (xml.attribute('TargetMode') == 'External') continue;
      relationships[id] = (type: type, path: _resolve(folder, target));
    }
  }

  static String _folderOf(String path) {
    final slash = path.lastIndexOf('/');
    return slash < 0 ? '' : path.substring(0, slash + 1);
  }

  static String _fileOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  /// [target] of a relationship, relative to [folder] unless it starts at
  /// the root.
  static String _resolve(String folder, String target) {
    final segments = <String>[];
    final full = target.startsWith('/')
        ? target.substring(1)
        : '$folder$target';
    for (final segment in full.split('/')) {
      if (segment == '..') {
        if (segments.isEmpty) {
          throw ReadFailure(XlsxReadError.damaged, 'target $target');
        }
        segments.removeLast();
      } else if (segment.isNotEmpty && segment != '.') {
        segments.add(segment);
      }
    }
    return segments.join('/');
  }
}

/// The text of a string item, `<si>` or `<is>`, which [xml] has just
/// opened: plain `<t>`, or the runs of rich text. Phonetic guides are left
/// out.
String _richText(XlsxXmlReader xml) {
  final end = xml.depth - 1;
  final buffer = StringBuffer();
  while (true) {
    final event = xml.next();
    if (event == XmlEvent.end && xml.depth == end) {
      return unescapeXstring(buffer.toString());
    }
    if (event != XmlEvent.start) continue;
    if (xml.name == 't') {
      buffer.write(xml.readText());
    } else if (xml.name == 'rPh' || xml.name == 'phoneticPr') {
      xml.skipElement();
    }
  }
}

final RegExp _xEscape = RegExp('_x([0-9A-Fa-f]{4})_');

/// Text with Excel's `_xHHHH_` escapes, used for characters that XML cannot
/// hold, turned back into those characters.
String unescapeXstring(String text) => text.contains('_x')
    ? text.replaceAllMapped(
        _xEscape,
        (match) => String.fromCharCode(int.parse(match.group(1)!, radix: 16)),
      )
    : text;

/// The errors a formula can give in Excel.
const Set<String> _errorCodes = <String>{
  '#NULL!',
  '#DIV/0!',
  '#VALUE!',
  '#REF!',
  '#NAME?',
  '#NUM!',
  '#N/A',
  '#GETTING_DATA',
  '#SPILL!',
  '#CALC!',
  '#FIELD!',
  '#BLOCKED!',
  '#CONNECT!',
  '#BUSY!',
  '#UNKNOWN!',
};

final RegExp _cellReference = RegExp(r'^([A-Z]{1,3})([0-9]{1,7})$');

final class _SheetReader {
  _SheetReader(
    this._xml,
    this._strings,
    this._kinds,
    this._date1904,
    this._limits, [
    this._cellStyles,
  ]);

  final XlsxXmlReader _xml;
  final List<String> _strings;
  final List<NumberKind> _kinds;
  final bool _date1904;
  final XlsxReadLimits _limits;

  /// The style of each cell format, when styles are read too. A cell with
  /// a style then counts even without a value.
  final List<XlsxStyle?>? _cellStyles;
  List<XlsxStyle?> _pendingStyles = <XlsxStyle?>[];

  /// The styles of the row [next] gave last, when styles are read.
  List<XlsxStyle?> lastStyles = const <XlsxStyle?>[];

  var _row = -1;
  var _column = -1;
  var _seenRoot = false;
  var _done = false;

  /// The row being gathered: its index and its cells.
  var _pendingIndex = -1;
  List<XlsxValue?> _pending = <XlsxValue?>[];

  /// The next row that holds a value, or `null` at the end of the sheet.
  XlsxRow? next() {
    if (_done) return null;
    while (true) {
      final event = _xml.next();
      if (event == XmlEvent.done) {
        _done = true;
        return _flush();
      }
      if (event == XmlEvent.end) {
        if (_xml.name == 'row') {
          final row = _flush();
          if (row != null) return row;
        }
        continue;
      }
      if (event != XmlEvent.start) continue;
      if (!_seenRoot) {
        _seenRoot = true;
        if (_xml.name != 'worksheet') {
          throw ReadFailure(
            XlsxReadError.damaged,
            '${_xml.part}: not a worksheet',
          );
        }
        continue;
      }
      switch (_xml.name) {
        case 'row':
          final r = _xml.attribute('r');
          _row = r == null ? _row + 1 : _number(r, 'row') - 1;
          if (_row < 0) _damaged('row $r');
          _column = -1;
        case 'c':
          final reference = _xml.attribute('r');
          if (reference == null) {
            _column++;
            if (_row < 0) _row = 0;
          } else {
            final match = _cellReference.firstMatch(reference);
            if (match == null) _damaged('cell $reference');
            _column = _columnIndex(match.group(1)!);
            _row = int.parse(match.group(2)!) - 1;
            if (_row < 0) _damaged('cell $reference');
          }
          final styles = _cellStyles;
          final index = int.tryParse(_xml.attribute('s') ?? '') ?? 0;
          final style = styles != null && index > 0 && index < styles.length
              ? styles[index]
              : null;
          final value = _cell();
          if (value != null || style != null) {
            final row = _place(_row, _column, value, style);
            if (row != null) return row;
          }
        case 'sheetData':
          break;
        default:
          if (_xml.depth > 1 && _xml.name != 'sheetData') _xml.skipElement();
      }
    }
  }

  /// Puts [value] in the row being gathered. When it belongs to another
  /// row, the row gathered so far is given back.
  XlsxRow? _place(int row, int column, XlsxValue? value, XlsxStyle? style) {
    if (row >= _limits.maxRows) {
      throw ReadFailure(XlsxReadError.tooManyRows, 'row ${row + 1}');
    }
    if (column >= _limits.maxColumns) {
      throw ReadFailure(XlsxReadError.tooManyColumns, 'column ${column + 1}');
    }
    XlsxRow? finished;
    if (row != _pendingIndex) {
      finished = _flush();
      _pendingIndex = row;
    }
    final cells = _pending;
    while (cells.length <= column) {
      cells.add(null);
    }
    if (value != null) cells[column] = value;
    if (_cellStyles != null) {
      final styles = _pendingStyles;
      while (styles.length <= column) {
        styles.add(null);
      }
      if (style != null) styles[column] = style;
    }
    return finished;
  }

  XlsxRow? _flush() {
    if (_pending.isEmpty) return null;
    final row = XlsxRow(index: _pendingIndex, cells: _pending);
    lastStyles = _pendingStyles;
    _pending = <XlsxValue?>[];
    _pendingStyles = <XlsxStyle?>[];
    _pendingIndex = -1;
    return row;
  }

  /// The value of the `<c>` element just opened, reading to its end.
  XlsxValue? _cell() {
    final type = _xml.attribute('t') ?? 'n';
    final style = int.tryParse(_xml.attribute('s') ?? '0') ?? 0;
    if (_xml.isEmpty) {
      _xml.next();
      return null;
    }
    String? raw;
    XlsxValue? inline;
    var formula = false;
    final end = _xml.depth - 1;
    while (true) {
      final event = _xml.next();
      if (event == XmlEvent.end && _xml.depth == end) break;
      if (event != XmlEvent.start) continue;
      switch (_xml.name) {
        case 'v':
          raw = _xml.readText();
        case 'is':
          inline = XlsxTextValue(_richText(_xml));
        case 'f':
          formula = true;
          _xml.skipElement();
        default:
          _xml.skipElement();
      }
    }
    if (type == 'inlineStr') return inline;
    if (raw == null) return null;
    switch (type) {
      case 's':
        final index = int.tryParse(raw.trim());
        if (index == null || index < 0 || index >= _strings.length) {
          _damaged('shared string $raw');
        }
        return XlsxTextValue(_strings[index]);
      case 'str':
        // Google Sheets saves a formula's error as text; read it as Excel
        // saves it.
        if (formula && _errorCodes.contains(raw)) return XlsxErrorValue(raw);
        return XlsxTextValue(unescapeXstring(raw));
      case 'b':
        final text = raw.trim();
        if (text == '1' || text == 'true') return const XlsxBoolValue(true);
        if (text == '0' || text == 'false') return const XlsxBoolValue(false);
        _damaged('boolean $raw');
      case 'e':
        return XlsxErrorValue(raw.trim());
      case 'd':
        return _isoDate(raw.trim());
      case 'n':
        if (raw.trim().isEmpty) return null;
        final number = plainDecimal(raw);
        if (number == null) _damaged('number $raw');
        final kind = style < _kinds.length ? _kinds[style] : NumberKind.number;
        if (kind != NumberKind.number) {
          final date = dateOfSerial(number, date1904: _date1904);
          if (date != null) {
            return kind == NumberKind.date
                ? XlsxDateValue(DateTime.utc(date.year, date.month, date.day))
                : XlsxDateTimeValue(date);
          }
        }
        return XlsxNumberValue(number, raw.trim());
      default:
        _damaged('cell type $type');
    }
  }

  XlsxValue _isoDate(String text) {
    final parsed = DateTime.tryParse(text);
    if (parsed == null) _damaged('date $text');
    final clock = DateTime.utc(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
      parsed.millisecond,
    );
    final hasTime =
        text.contains('T') &&
        (clock.hour != 0 ||
            clock.minute != 0 ||
            clock.second != 0 ||
            clock.millisecond != 0);
    return hasTime ? XlsxDateTimeValue(clock) : XlsxDateValue(clock);
  }

  int _number(String text, String what) {
    final value = int.tryParse(text);
    if (value == null) _damaged('$what $text');
    return value;
  }

  static int _columnIndex(String name) =>
      name.codeUnits.fold(0, (index, unit) => index * 26 + unit - 0x40) - 1;

  Never _damaged(String what) =>
      throw ReadFailure(XlsxReadError.damaged, '${_xml.part}: $what');
}

/// The merged cells, notes and cell styles of one worksheet, as read by
/// [readXlsxSheetDetails].
final class XlsxSheetDetails {
  XlsxSheetDetails._({
    required this.name,
    required this.merges,
    required this.comments,
    required List<XlsxStyle?> styles,
    required Map<int, Map<int, int>> cellStyles,
  }) : _styles = styles,
       _cellStyles = cellStyles;

  final String name;

  /// The merged ranges, such as `A1:F1`, in the order of the file.
  final List<XlsxRange> merges;

  /// The notes on cells, in the order of the file.
  final List<XlsxComment> comments;

  final List<XlsxStyle?> _styles;
  final Map<int, Map<int, int>> _cellStyles;

  /// The style of the cell at [row] and [column], counted from 0, or `null`
  /// when it has the default look. A cell can have a style and no value.
  XlsxStyle? styleAt(int row, int column) {
    final style = _cellStyles[row]?[column];
    return style == null ? null : _styles[style];
  }
}
