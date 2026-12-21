import 'dart:convert' show utf8, latin1;
import 'dart:typed_data' show ByteData, Endian, Uint8List;

import 'package:archive/archive.dart'
    show Inflate, InputStream, OutputMemoryStream, getCrc32;

import 'xlsx_read_limits.dart';
import 'xlsx_read_result.dart';

const int _endSignature = 0x06054b50;
const int _centralSignature = 0x02014b50;
const int _localSignature = 0x04034b50;
const int _endSize = 22;
const int _centralSize = 46;
const int _localSize = 30;
const int _stored = 0;
const int _deflated = 8;
const int _encryptedFlag = 0x0001;
const int _utf8Flag = 0x0800;
// Unpacked parts up to this size are not held to the compression ratio.
const int _ratioGrace = 1024 * 1024;

/// The first bytes of an OLE compound file: an old `.xls`, or an `.xlsx`
/// saved with a password.
const List<int> _oleSignature = <int>[0xD0, 0xCF, 0x11, 0xE0];

/// One entry of the central directory.
final class _Entry {
  _Entry(this.method, this.crc, this.packedSize, this.size, this.localOffset);

  final int method;
  final int crc;
  final int packedSize;
  final int size;
  final int localOffset;
}

/// The entries of a zip file, read from its central directory. Parts are
/// unpacked one at a time, on demand, within [limits].
final class XlsxZipReader {
  XlsxZipReader._(this._bytes, this._entries, this._limits);

  /// Throws [ReadFailure] when [bytes] is not a zip this reader can open.
  factory XlsxZipReader(Uint8List bytes, XlsxReadLimits limits) {
    final maxFile = limits.maxFileBytes;
    if (maxFile != null && bytes.length > maxFile) {
      throw ReadFailure(
        XlsxReadError.tooLarge,
        'file of ${bytes.length} bytes',
      );
    }
    if (_startsWith(bytes, _oleSignature)) {
      throw const ReadFailure(XlsxReadError.legacyOrEncrypted);
    }
    final data = ByteData.sublistView(bytes);
    final end = _findEnd(bytes, data);
    if (end < 0) {
      // A zip that starts right but has lost its end was cut short.
      if (_startsWith(bytes, const <int>[0x50, 0x4B, 0x03, 0x04])) {
        throw const ReadFailure(XlsxReadError.damaged, 'cut short');
      }
      throw const ReadFailure(XlsxReadError.notXlsx, 'no zip directory');
    }
    final disk = data.getUint16(end + 4, Endian.little);
    final directoryDisk = data.getUint16(end + 6, Endian.little);
    final count = data.getUint16(end + 10, Endian.little);
    final directorySize = data.getUint32(end + 12, Endian.little);
    final directoryOffset = data.getUint32(end + 16, Endian.little);
    if (disk != 0 || directoryDisk != 0) {
      throw const ReadFailure(XlsxReadError.unsupported, 'split zip');
    }
    if (count == 0xFFFF ||
        directorySize == 0xFFFFFFFF ||
        directoryOffset == 0xFFFFFFFF) {
      throw const ReadFailure(XlsxReadError.unsupported, 'ZIP64');
    }
    if (directoryOffset + directorySize > end) {
      throw const ReadFailure(XlsxReadError.damaged, 'zip directory');
    }
    final entries = <String, _Entry>{};
    var at = directoryOffset;
    for (var i = 0; i < count; i++) {
      if (at + _centralSize > end ||
          data.getUint32(at, Endian.little) != _centralSignature) {
        throw const ReadFailure(XlsxReadError.damaged, 'zip directory');
      }
      final flags = data.getUint16(at + 8, Endian.little);
      final method = data.getUint16(at + 10, Endian.little);
      final crc = data.getUint32(at + 16, Endian.little);
      final packedSize = data.getUint32(at + 20, Endian.little);
      final size = data.getUint32(at + 24, Endian.little);
      final nameLength = data.getUint16(at + 28, Endian.little);
      final extraLength = data.getUint16(at + 30, Endian.little);
      final commentLength = data.getUint16(at + 32, Endian.little);
      final localOffset = data.getUint32(at + 42, Endian.little);
      final nameStart = at + _centralSize;
      final next = nameStart + nameLength + extraLength + commentLength;
      if (next > end) {
        throw const ReadFailure(XlsxReadError.damaged, 'zip directory');
      }
      if (packedSize == 0xFFFFFFFF ||
          size == 0xFFFFFFFF ||
          localOffset == 0xFFFFFFFF) {
        throw const ReadFailure(XlsxReadError.unsupported, 'ZIP64');
      }
      final nameBytes = Uint8List.sublistView(
        bytes,
        nameStart,
        nameStart + nameLength,
      );
      final name = flags & _utf8Flag != 0
          ? _utf8OrDamaged(nameBytes)
          : latin1.decode(nameBytes);
      final key = partKey(name);
      if (entries.containsKey(key)) {
        throw ReadFailure(XlsxReadError.damaged, 'two entries named $name');
      }
      // A part only matters when it is read; record what is needed to judge
      // it then.
      entries[key] = flags & _encryptedFlag != 0
          ? _Entry(-1, crc, packedSize, size, localOffset)
          : _Entry(method, crc, packedSize, size, localOffset);
      at = next;
    }
    return XlsxZipReader._(bytes, entries, limits);
  }

  final Uint8List _bytes;
  final Map<String, _Entry> _entries;
  final XlsxReadLimits _limits;
  var _unpacked = 0;

  /// Whether the zip holds [path].
  bool has(String path) => _entries.containsKey(partKey(path));

  /// The unpacked bytes of [path], or `null` when the zip does not hold it.
  /// Throws [ReadFailure] when the entry is broken or over a limit.
  Uint8List? read(String path) {
    final entry = _entries[partKey(path)];
    if (entry == null) return null;
    if (entry.method == -1) {
      throw const ReadFailure(XlsxReadError.legacyOrEncrypted);
    }
    if (entry.method != _stored && entry.method != _deflated) {
      throw ReadFailure(
        XlsxReadError.unsupported,
        'compression ${entry.method} in $path',
      );
    }
    final allowed = _allowance(entry.packedSize);
    if (entry.size > allowed) {
      throw ReadFailure(XlsxReadError.tooLarge, path);
    }
    final data = ByteData.sublistView(_bytes);
    final local = entry.localOffset;
    if (local + _localSize > _bytes.length ||
        data.getUint32(local, Endian.little) != _localSignature) {
      throw ReadFailure(XlsxReadError.damaged, path);
    }
    final start =
        local +
        _localSize +
        data.getUint16(local + 26, Endian.little) +
        data.getUint16(local + 28, Endian.little);
    final stop = start + entry.packedSize;
    if (stop > _bytes.length) {
      throw ReadFailure(XlsxReadError.damaged, path);
    }
    final packed = Uint8List.sublistView(_bytes, start, stop);
    final Uint8List content;
    if (entry.method == _stored) {
      content = packed;
    } else {
      content = _inflate(packed, allowed, path);
    }
    if (content.length != entry.size || getCrc32(content) != entry.crc) {
      throw ReadFailure(XlsxReadError.damaged, path);
    }
    _unpacked += content.length;
    return content;
  }

  /// How many bytes an entry of [packedSize] may unpack to now.
  int _allowance(int packedSize) {
    var allowed = packedSize * _limits.maxCompressionRatio;
    if (allowed < _ratioGrace) allowed = _ratioGrace;
    final total = _limits.maxUnpackedBytes;
    if (total != null && total - _unpacked < allowed) {
      allowed = total - _unpacked;
    }
    return allowed < 0 ? 0 : allowed;
  }

  static Uint8List _inflate(Uint8List packed, int allowed, String path) {
    final output = _BoundedOutput(allowed);
    try {
      return Inflate(packed, output: output).getBytes();
    } on _OverLimit {
      throw ReadFailure(XlsxReadError.tooLarge, path);
    } on Exception {
      // Malformed deflate data, whatever the archive version calls it.
      throw ReadFailure(XlsxReadError.damaged, path);
    } on RangeError {
      throw ReadFailure(XlsxReadError.damaged, path);
    }
  }

  static int _findEnd(Uint8List bytes, ByteData data) {
    // The directory end is 22 bytes plus a comment of at most 65535.
    final last = bytes.length - _endSize;
    final first = last - 0xFFFF < 0 ? 0 : last - 0xFFFF;
    for (var at = last; at >= first; at--) {
      if (data.getUint32(at, Endian.little) == _endSignature &&
          at + _endSize + data.getUint16(at + 20, Endian.little) ==
              bytes.length) {
        return at;
      }
    }
    return -1;
  }

  static String _utf8OrDamaged(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      throw const ReadFailure(XlsxReadError.damaged, 'entry name');
    }
  }

  static bool _startsWith(Uint8List bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }
}

/// How the package compares part names: without a leading `/`, and without
/// regard to case, as Open Packaging Conventions require.
String partKey(String name) =>
    (name.startsWith('/') ? name.substring(1) : name).toLowerCase();

final class _OverLimit implements Exception {
  const _OverLimit();
}

/// A memory output that refuses to grow past [_limit], so a zip bomb stops
/// at the limit instead of filling the memory first.
final class _BoundedOutput extends OutputMemoryStream {
  _BoundedOutput(this._limit);

  final int _limit;

  void _room(int more) {
    if (length + more > _limit) throw const _OverLimit();
  }

  @override
  void writeByte(int value) {
    _room(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _room(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }

  @override
  void writeStream(InputStream stream) {
    _room(stream.length);
    super.writeStream(stream);
  }

  @override
  void writeBackReference(int distance, int count) {
    _room(count);
    super.writeBackReference(distance, count);
  }
}
