import 'dart:convert' show Utf8Decoder;
import 'dart:typed_data' show Uint8List;

import 'xlsx_read_result.dart';

/// What [XlsxXmlReader.next] found.
enum XmlEvent { start, end, text, done }

const int _lt = 0x3C; // <
const int _gt = 0x3E; // >
const int _slash = 0x2F; // /
const int _question = 0x3F; // ?
const int _bang = 0x21; // !
const int _equals = 0x3D; // =
const int _quote = 0x22; // "
const int _apostrophe = 0x27; // '
const int _colon = 0x3A; // :
const int _ampersand = 0x26; // &
const int _cr = 0x0D;
const int _lf = 0x0A;
const int _tab = 0x09;

/// A small pull parser for the XML inside a workbook, reading UTF-8 bytes in
/// place.
///
/// It reads elements, attributes, text, CDATA, comments and processing
/// instructions, and checks that every element closes. It refuses a
/// document type declaration, so no entity can expand, and decodes only
/// the five predefined entities and character references. Names are
/// compared without their namespace prefix, which also reads the strict
/// form of the format and files that use a prefix such as `x:`.
///
/// It reads a part held whole, or a part that arrives a piece at a time
/// ([XlsxXmlReader.pieces]); then it holds only the token it is reading and
/// what is left of the last piece.
///
/// Every problem throws a [ReadFailure] naming [part].
final class XlsxXmlReader {
  XlsxXmlReader(Uint8List bytes, this.part) : _bytes = bytes, _more = null {
    _start();
  }

  /// Reads the pieces that [more] gives, until it gives `null`.
  XlsxXmlReader.pieces(Uint8List? Function() more, this.part)
    : _bytes = Uint8List(0),
      _more = more {
    _have(2);
    _start();
  }

  void _start() {
    if (_bytes.length >= 2 &&
        ((_bytes[0] == 0xFE && _bytes[1] == 0xFF) ||
            (_bytes[0] == 0xFF && _bytes[1] == 0xFE))) {
      throw ReadFailure(XlsxReadError.unsupported, 'UTF-16 XML in $part');
    }
    if (_bytes.length >= 3 &&
        _bytes[0] == 0xEF &&
        _bytes[1] == 0xBB &&
        _bytes[2] == 0xBF) {
      _at = 3;
    }
  }

  Uint8List _bytes;
  Uint8List? Function()? _more;

  /// Whether the byte [ahead] places after the current one is held, taking
  /// in pieces as needed. Bytes before the current one are let go.
  bool _have(int ahead) {
    while (_at + ahead >= _bytes.length) {
      final more = _more;
      if (more == null) return false;
      final piece = more();
      if (piece == null) {
        _more = null;
        return false;
      }
      final kept = _bytes.length - _at;
      _bytes = Uint8List(kept + piece.length)
        ..setRange(0, kept, _bytes, _at)
        ..setRange(kept, kept + piece.length, piece);
      _at = 0;
    }
    return true;
  }

  /// Takes in pieces until the whole token that starts at the current byte
  /// is held, so the scanning below never meets the end of a piece.
  void _loadToken() {
    if (_more == null || !_have(0)) return;
    if (_bytes[_at] != _lt) {
      // Text: up to the next <.
      var ahead = 0;
      while (true) {
        final bytes = _bytes;
        var i = _at + ahead;
        while (i < bytes.length && bytes[i] != _lt) {
          i++;
        }
        if (i < bytes.length) return;
        ahead = i - _at;
        if (!_have(ahead)) return;
      }
    }
    _have(8);
    final String? stop;
    if (_startsAt(_at, '<!--')) {
      stop = '-->';
    } else if (_startsAt(_at, '<![CDATA[')) {
      stop = ']]>';
    } else if (_startsAt(_at, '<?')) {
      stop = '?>';
    } else {
      stop = null;
    }
    if (stop != null) {
      var ahead = 2;
      while (_have(ahead + stop.length - 1)) {
        if (_startsAt(_at + ahead, stop)) return;
        ahead++;
      }
      return;
    }
    // A tag: up to the first > outside quotes.
    var quote = 0;
    var ahead = 1;
    while (true) {
      final bytes = _bytes;
      var i = _at + ahead;
      while (i < bytes.length) {
        final byte = bytes[i];
        if (quote != 0) {
          if (byte == quote) quote = 0;
        } else if (byte == _gt) {
          return;
        } else if (byte == _quote || byte == _apostrophe) {
          quote = byte;
        }
        i++;
      }
      ahead = i - _at;
      if (!_have(ahead)) return;
    }
  }

  /// The part being read, for failures.
  final String part;

  static const Utf8Decoder _utf8 = Utf8Decoder();

  var _at = 0;
  final List<String> _open = <String>[];
  var _rootSeen = false;
  var _closeNext = false;

  /// The local name of the element of the last start or end event.
  String name = '';

  /// The text of the last text event, entities decoded.
  String text = '';

  /// Whether the last start event was an empty element, `<a/>`. Its end
  /// event follows at once.
  bool isEmpty = false;

  final Map<String, String> _attributes = <String, String>{};

  /// How deep the current element is, the root being 1.
  int get depth => _open.length;

  /// The attribute of the last start event with this local name.
  String? attribute(String localName) => _attributes[localName];

  /// Moves to the next event.
  XmlEvent next() {
    if (_closeNext) {
      _closeNext = false;
      name = _open.removeLast();
      return XmlEvent.end;
    }
    while (true) {
      _loadToken();
      if (_at >= _bytes.length) {
        if (_open.isNotEmpty || !_rootSeen) _fail('ends early');
        return XmlEvent.done;
      }
      if (_bytes[_at] != _lt) {
        final start = _at;
        while (_at < _bytes.length && _bytes[_at] != _lt) {
          _at++;
        }
        if (_open.isEmpty) {
          if (!_isSpace(start, _at)) _fail('text outside the root');
          continue;
        }
        text = _decodeText(start, _at);
        return XmlEvent.text;
      }
      final after = _at + 1 < _bytes.length ? _bytes[_at + 1] : -1;
      if (after == _question) {
        _at = _indexOf(const <int>[_question, _gt], _at + 2) + 2;
        continue;
      }
      if (after == _bang) {
        if (_startsAt(_at, '<!--')) {
          _at = _indexOfText('-->', _at + 4) + 3;
          continue;
        }
        if (_startsAt(_at, '<![CDATA[')) {
          if (_open.isEmpty) _fail('CDATA outside the root');
          final start = _at + 9;
          final stop = _indexOfText(']]>', start);
          _at = stop + 3;
          text = _lineEnds(_decode(start, stop));
          return XmlEvent.text;
        }
        // <!DOCTYPE and anything else: refused, so nothing can expand.
        _fail('document type declaration');
      }
      if (after == _slash) return _endTag();
      return _startTag();
    }
  }

  /// Skips to the end of the element that the last start event opened.
  void skipElement() {
    final target = depth - 1;
    while (depth > target) {
      next();
    }
  }

  /// The text inside the element that the last start event opened, with
  /// the text of the elements in it, up to its end.
  String readText() {
    final target = depth - 1;
    final buffer = StringBuffer();
    while (true) {
      final event = next();
      if (event == XmlEvent.text) buffer.write(text);
      if (event == XmlEvent.end && depth == target) return buffer.toString();
    }
  }

  XmlEvent _startTag() {
    if (_rootSeen && _open.isEmpty) _fail('two root elements');
    _at++;
    name = _localName(_readName());
    _attributes.clear();
    while (true) {
      _skipSpace();
      if (_at >= _bytes.length) _fail('ends early');
      final byte = _bytes[_at];
      if (byte == _gt) {
        _at++;
        isEmpty = false;
        break;
      }
      if (byte == _slash) {
        if (_at + 1 >= _bytes.length || _bytes[_at + 1] != _gt) {
          _fail('bad empty element');
        }
        _at += 2;
        isEmpty = true;
        _closeNext = true;
        break;
      }
      final attributeName = _readName();
      _skipSpace();
      if (_at >= _bytes.length || _bytes[_at] != _equals) {
        _fail('attribute without a value');
      }
      _at++;
      _skipSpace();
      if (_at >= _bytes.length) _fail('ends early');
      final quote = _bytes[_at];
      if (quote != _quote && quote != _apostrophe) _fail('unquoted attribute');
      final start = _at + 1;
      final stop = _indexOf(<int>[quote], start);
      _at = stop + 1;
      _attributes[_localName(attributeName)] = _decodeText(
        start,
        stop,
        attribute: true,
      );
    }
    _rootSeen = true;
    _open.add(name);
    return XmlEvent.start;
  }

  XmlEvent _endTag() {
    _at += 2;
    final closed = _localName(_readName());
    _skipSpace();
    if (_at >= _bytes.length || _bytes[_at] != _gt) _fail('bad end tag');
    _at++;
    if (_open.isEmpty || _open.last != closed) _fail('</$closed> out of place');
    name = _open.removeLast();
    return XmlEvent.end;
  }

  String _readName() {
    final start = _at;
    while (_at < _bytes.length && _isNameByte(_bytes[_at])) {
      _at++;
    }
    if (_at == start) _fail('missing name');
    return _decode(start, _at);
  }

  static String _localName(String name) {
    final colon = name.indexOf(':');
    return colon < 0 ? name : name.substring(colon + 1);
  }

  void _skipSpace() {
    while (_at < _bytes.length && _isSpaceByte(_bytes[_at])) {
      _at++;
    }
  }

  bool _isSpace(int start, int stop) {
    for (var i = start; i < stop; i++) {
      if (!_isSpaceByte(_bytes[i])) return false;
    }
    return true;
  }

  static bool _isSpaceByte(int byte) =>
      byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D;

  static bool _isNameByte(int byte) =>
      byte >= 0x80 ||
      (byte >= 0x61 && byte <= 0x7A) ||
      (byte >= 0x41 && byte <= 0x5A) ||
      (byte >= 0x30 && byte <= 0x39) ||
      byte == _colon ||
      byte == 0x5F ||
      byte == 0x2D ||
      byte == 0x2E;

  bool _startsAt(int at, String ascii) {
    if (at + ascii.length > _bytes.length) return false;
    for (var i = 0; i < ascii.length; i++) {
      if (_bytes[at + i] != ascii.codeUnitAt(i)) return false;
    }
    return true;
  }

  int _indexOf(List<int> pattern, int from) {
    for (var at = from; at + pattern.length <= _bytes.length; at++) {
      var match = true;
      for (var i = 0; i < pattern.length; i++) {
        if (_bytes[at + i] != pattern[i]) {
          match = false;
          break;
        }
      }
      if (match) return at;
    }
    _fail('ends early');
  }

  int _indexOfText(String ascii, int from) => _indexOf(ascii.codeUnits, from);

  String _decode(int start, int stop) {
    try {
      return _utf8.convert(_bytes, start, stop);
    } on FormatException {
      _fail('not UTF-8');
    }
  }

  /// Text or an attribute value, with entities expanded and line ends
  /// normalized as XML 1.0 (section 2.11) asks: a literal CR LF or a lone CR
  /// becomes LF. Excel on Windows writes CR LF inside cell text. In an
  /// attribute value every literal tab, CR and LF then becomes a space
  /// (section 3.3.3). A character reference such as `&#13;` is kept as is.
  String _decodeText(int start, int stop, {bool attribute = false}) {
    var hasEntity = false;
    var hasSpecial = false;
    for (var i = start; i < stop; i++) {
      final byte = _bytes[i];
      if (byte == _ampersand) {
        hasEntity = true;
      } else if (byte == _lt && !hasEntity) {
        _fail('< in text');
      } else if (byte == _cr || (attribute && (byte == _lf || byte == _tab))) {
        hasSpecial = true;
      }
    }
    var raw = _decode(start, stop);
    if (hasSpecial) {
      raw = _lineEnds(raw);
      if (attribute) raw = raw.replaceAll(_attributeSpace, ' ');
    }
    return hasEntity ? _entities(raw) : raw;
  }

  static final RegExp _attributeSpace = RegExp('[\t\n]');

  static String _lineEnds(String raw) => raw.contains('\r')
      ? raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n')
      : raw;

  String _entities(String raw) {
    final buffer = StringBuffer();
    var at = 0;
    while (true) {
      final amp = raw.indexOf('&', at);
      if (amp < 0) {
        buffer.write(raw.substring(at));
        return buffer.toString();
      }
      buffer.write(raw.substring(at, amp));
      final semicolon = raw.indexOf(';', amp);
      if (semicolon < 0 || semicolon - amp > 12) _fail('bad entity');
      final entity = raw.substring(amp + 1, semicolon);
      switch (entity) {
        case 'lt':
          buffer.write('<');
        case 'gt':
          buffer.write('>');
        case 'amp':
          buffer.write('&');
        case 'quot':
          buffer.write('"');
        case 'apos':
          buffer.write("'");
        default:
          buffer.writeCharCode(_characterReference(entity));
      }
      at = semicolon + 1;
    }
  }

  int _characterReference(String entity) {
    int? code;
    if (entity.startsWith('#x')) {
      code = int.tryParse(entity.substring(2), radix: 16);
    } else if (entity.startsWith('#')) {
      code = int.tryParse(entity.substring(1));
    }
    if (code == null ||
        code < 1 ||
        code > 0x10FFFF ||
        (code >= 0xD800 && code <= 0xDFFF)) {
      _fail('unknown entity &$entity;');
    }
    return code;
  }

  Never _fail(String why) =>
      throw ReadFailure(XlsxReadError.damaged, '$part: $why');
}
