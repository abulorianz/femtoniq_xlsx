import 'dart:convert' show ascii;
import 'dart:typed_data' show ByteData, Endian, Uint8List;

import 'package:archive/archive.dart' show getCrc32;

import 'xlsx_deflate.dart';

// Sizes follow the data of each entry, as they are not known before it.
const int _sizesAfterData = 0x0008;
const int _deflate = 8;
const int _version = 20;
// 2000-01-01 00:00, so nothing but the content decides the bytes.
const int _date = (20 << 9) | (1 << 5) | 1;
// Above this a zip needs the ZIP64 format.
const int _maxSize = 0xFFFFFFFF;

/// A zip archive written front to back, one entry at a time.
final class XlsxZip {
  XlsxZip(this._output);

  final void Function(List<int> bytes) _output;
  final List<_Record> _records = <_Record>[];
  var _offset = 0;

  /// Starts the entry [path]. Close it before opening another or [finish].
  XlsxZipEntry open(String path) {
    final record = _Record(ascii.encode(path), _offset);
    _write(
      _fields(const <(int, int)>[
        (4, 0x04034b50),
        (2, _version),
        (2, _sizesAfterData),
        (2, _deflate),
        (2, 0),
        (2, _date),
        (4, 0),
        (4, 0),
        (4, 0),
      ]),
    );
    _write(_fields(<(int, int)>[(2, record.name.length), (2, 0)]));
    _write(record.name);
    return XlsxZipEntry._(this, record);
  }

  /// Writes the directory that ends the archive.
  void finish() {
    final start = _offset;
    for (final record in _records) {
      _write(
        _fields(<(int, int)>[
          (4, 0x02014b50),
          (2, _version),
          (2, _version),
          (2, _sizesAfterData),
          (2, _deflate),
          (2, 0),
          (2, _date),
          (4, record.crc),
          (4, record.compressed),
          (4, record.size),
          (2, record.name.length),
          (2, 0),
          (2, 0),
          (2, 0),
          (2, 0),
          (4, 0),
          (4, record.offset),
        ]),
      );
      _write(record.name);
    }
    _write(
      _fields(<(int, int)>[
        (4, 0x06054b50),
        (2, 0),
        (2, 0),
        (2, _records.length),
        (2, _records.length),
        (4, _offset - start),
        (4, start),
        (2, 0),
      ]),
    );
  }

  void _write(List<int> bytes) {
    _offset += bytes.length;
    if (_offset > _maxSize) {
      throw StateError('the file is over 4 GB');
    }
    _output(bytes);
  }
}

/// One entry of an [XlsxZip] being written.
final class XlsxZipEntry {
  XlsxZipEntry._(this._zip, this._record);

  final XlsxZip _zip;
  final _Record _record;
  late final Sink<List<int>> _sink = deflateSink((bytes) {
    _record.compressed += bytes.length;
    _zip._write(bytes);
  });

  void add(List<int> bytes) {
    _record.size += bytes.length;
    if (_record.size > _maxSize) {
      throw StateError('a sheet is over 4 GB');
    }
    _record.crc = getCrc32(bytes, _record.crc);
    _sink.add(bytes);
  }

  void close() {
    _sink.close();
    _zip._write(
      _fields(<(int, int)>[
        (4, 0x08074b50),
        (4, _record.crc),
        (4, _record.compressed),
        (4, _record.size),
      ]),
    );
    _zip._records.add(_record);
  }
}

final class _Record {
  _Record(this.name, this.offset);

  final Uint8List name;
  final int offset;
  var crc = 0;
  var compressed = 0;
  var size = 0;
}

/// Little-endian numbers, each given as its width in bytes and its value.
Uint8List _fields(List<(int, int)> fields) {
  final data = ByteData(fields.fold(0, (total, field) => total + field.$1));
  var at = 0;
  for (final (width, value) in fields) {
    if (width == 2) {
      data.setUint16(at, value, Endian.little);
    } else {
      data.setUint32(at, value, Endian.little);
    }
    at += width;
  }
  return data.buffer.asUint8List();
}
