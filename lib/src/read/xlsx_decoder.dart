import 'dart:typed_data' show Uint8List;

import 'xlsx_date_reading.dart';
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
    final _SheetEntry? sheet;
    if (name != null) {
      sheet = book.sheets.where((s) => s.name == name).firstOrNull;
    } else {
      final at = index ?? 0;
      sheet = at < book.sheets.length ? book.sheets[at] : null;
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
    return XlsxSheetData(name: sheet.name, rows: book.readSheet(sheet));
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

  List<List<XlsxValue?>> readSheet(_SheetEntry sheet) {
    final kinds = _numberKinds();
    final strings = _sharedStringList();
    final bytes = _zip.read(sheet.path);
    if (bytes == null) {
      throw ReadFailure(XlsxReadError.damaged, 'missing ${sheet.path}');
    }
    return _SheetReader(
      XlsxXmlReader(bytes, sheet.path),
      strings,
      kinds,
      _date1904,
      _limits,
    ).read();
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
    this._limits,
  );

  final XlsxXmlReader _xml;
  final List<String> _strings;
  final List<NumberKind> _kinds;
  final bool _date1904;
  final XlsxReadLimits _limits;
  final List<List<XlsxValue?>> _rows = <List<XlsxValue?>>[];

  List<List<XlsxValue?>> read() {
    var row = -1;
    var column = -1;
    var seenRoot = false;
    while (true) {
      final event = _xml.next();
      if (event == XmlEvent.done) break;
      if (event != XmlEvent.start) continue;
      if (!seenRoot) {
        seenRoot = true;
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
          row = r == null ? row + 1 : _number(r, 'row') - 1;
          if (row < 0) _damaged('row $r');
          column = -1;
        case 'c':
          final reference = _xml.attribute('r');
          if (reference == null) {
            column++;
            if (row < 0) row = 0;
          } else {
            final match = _cellReference.firstMatch(reference);
            if (match == null) _damaged('cell $reference');
            column = _columnIndex(match.group(1)!);
            row = int.parse(match.group(2)!) - 1;
            if (row < 0) _damaged('cell $reference');
          }
          final value = _cell();
          if (value != null) _place(row, column, value);
        case 'sheetData':
          break;
        default:
          if (_xml.depth > 1 && _xml.name != 'sheetData') _xml.skipElement();
      }
    }
    return _rows;
  }

  void _place(int row, int column, XlsxValue value) {
    if (row >= _limits.maxRows) {
      throw ReadFailure(XlsxReadError.tooManyRows, 'row ${row + 1}');
    }
    if (column >= _limits.maxColumns) {
      throw ReadFailure(XlsxReadError.tooManyColumns, 'column ${column + 1}');
    }
    while (_rows.length <= row) {
      _rows.add(<XlsxValue?>[]);
    }
    final cells = _rows[row];
    while (cells.length <= column) {
      cells.add(null);
    }
    cells[column] = value;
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
