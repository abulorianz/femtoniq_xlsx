import 'xlsx_style.dart';
import 'xlsx_xml.dart';

// Format codes Excel has built in; any other one is declared from 164 on.
const Map<String, int> _builtInFormats = <String, int>{
  'General': 0,
  '0': 1,
  '0.00': 2,
  '#,##0': 3,
  '#,##0.00': 4,
  '0%': 9,
  '0.00%': 10,
  '@': 49,
};
const int _firstCustomFormat = 164;

typedef _CellFormat = (
  int format,
  int font,
  int fill,
  int border,
  XlsxAlign?,
  bool locked,
);

/// The styles a workbook uses, written as `styles.xml`.
final class XlsxStyleSheet {
  final Map<String, int> _numberFormats = <String, int>{};
  final Map<XlsxFont, int> _fonts = <XlsxFont, int>{const XlsxFont(): 0};
  // Excel expects the first two fills to be these.
  final List<String> _fills = <String>[
    '<fill><patternFill patternType="none"/></fill>',
    '<fill><patternFill patternType="gray125"/></fill>',
  ];
  final Map<XlsxColor, int> _fillIds = <XlsxColor, int>{};
  final Map<XlsxBorder, int> _borders = <XlsxBorder, int>{
    const XlsxBorder(): 0,
  };
  final Map<_CellFormat, int> _cells = <_CellFormat, int>{
    (0, 0, 0, 0, null, true): 0,
  };

  /// The index a cell refers to. [formatCode] is the number format in use.
  int indexOf(XlsxStyle style, {required String formatCode}) {
    final key = (
      _numberFormat(formatCode),
      _font(style.font ?? const XlsxFont()),
      _fill(style.fill),
      _border(style.border ?? const XlsxBorder()),
      style.align,
      style.locked,
    );
    return _cells.putIfAbsent(key, () => _cells.length);
  }

  // The looks conditional formats put over a cell, by their XML.
  final Map<String, int> _differences = <String, int>{};

  /// The index a conditional format refers to.
  int differentialIndexOf({XlsxColor? fill, XlsxColor? textColor}) {
    final xml =
        '<dxf>'
        '${textColor == null ? '' : '<font><color rgb="${_rgb(textColor)}"/></font>'}'
        '${fill == null ? '' : '<fill><patternFill><bgColor rgb="${_rgb(fill)}"/></patternFill></fill>'}'
        '</dxf>';
    return _differences.putIfAbsent(xml, () => _differences.length);
  }

  int _numberFormat(String code) =>
      _builtInFormats[code] ??
      _numberFormats.putIfAbsent(
        code,
        () => _firstCustomFormat + _numberFormats.length,
      );

  int _font(XlsxFont font) {
    // Written so that NaN is refused too.
    if (!(font.size >= 1 && font.size <= 409)) {
      throw ArgumentError.value(font.size, 'size', 'not from 1 to 409');
    }
    if (font.name.isEmpty || font.name.length > 31) {
      throw ArgumentError.value(font.name, 'name', 'not 1 to 31 characters');
    }
    final color = font.color;
    if (color != null) _rgb(color);
    return _fonts.putIfAbsent(font, () => _fonts.length);
  }

  int _fill(XlsxColor? color) {
    if (color == null) return 0;
    return _fillIds.putIfAbsent(color, () {
      _fills.add(
        '<fill><patternFill patternType="solid">'
        '<fgColor rgb="${_rgb(color)}"/><bgColor indexed="64"/>'
        '</patternFill></fill>',
      );
      return _fills.length - 1;
    });
  }

  int _border(XlsxBorder border) {
    final color = border.color;
    if (color != null) _rgb(color);
    return _borders.putIfAbsent(border, () => _borders.length);
  }

  String xml() {
    final numberFormats = _numberFormats.isEmpty
        ? ''
        : '<numFmts count="${_numberFormats.length}">'
              '${_numberFormats.entries.map((e) => '<numFmt numFmtId="${e.value}" formatCode="${escapeXml(e.key)}"/>').join()}'
              '</numFmts>';
    return '<styleSheet xmlns="$spreadsheetNamespace">$numberFormats'
        '${_list('fonts', _fonts.keys.map(_fontXml))}'
        '${_list('fills', _fills)}'
        '${_list('borders', _borders.keys.map(_borderXml))}'
        '<cellStyleXfs count="1">'
        '<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '${_list('cellXfs', _cells.keys.map(_cellXml))}'
        '<cellStyles count="1">'
        '<cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
        '${_differences.isEmpty ? '' : _list('dxfs', _differences.keys)}'
        '</styleSheet>';
  }
}

String _list(String tag, Iterable<String> items) =>
    '<$tag count="${items.length}">${items.join()}</$tag>';

/// The `AARRGGBB` text of [color].
String _rgb(XlsxColor color) {
  if (color.rgb < 0 || color.rgb > 0xFFFFFF) {
    throw ArgumentError.value(
      color.rgb,
      'rgb',
      'not from 0x000000 to 0xFFFFFF',
    );
  }
  return 'FF${color.rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

String _fontXml(XlsxFont font) {
  final color = font.color;
  // The same text on the VM and the web, where `12.0` prints as `12`.
  final size = font.size == font.size.truncateToDouble()
      ? font.size.toInt()
      : font.size;
  return '<font>'
      '${font.bold ? '<b/>' : ''}'
      '${font.italic ? '<i/>' : ''}'
      '${font.underline ? '<u/>' : ''}'
      '<sz val="$size"/>'
      '${color == null ? '' : '<color rgb="${_rgb(color)}"/>'}'
      '<name val="${escapeXml(font.name)}"/></font>';
}

String _borderXml(XlsxBorder border) {
  final color = border.color;
  String side(String tag, XlsxLine? line) {
    if (line == null) return '<$tag/>';
    final style = line == XlsxLine.doubled ? 'double' : line.name;
    return color == null
        ? '<$tag style="$style"/>'
        : '<$tag style="$style"><color rgb="${_rgb(color)}"/></$tag>';
  }

  return '<border>${side('left', border.left)}${side('right', border.right)}'
      '${side('top', border.top)}${side('bottom', border.bottom)}'
      '<diagonal/></border>';
}

String _cellXml(_CellFormat cell) {
  final (format, font, fill, border, align, locked) = cell;
  final attributes =
      'numFmtId="$format" fontId="$font" fillId="$fill" borderId="$border" '
      'xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" '
      'applyBorder="1"';
  final protection = locked ? '' : '<protection locked="0"/>';
  final applied = locked ? '' : ' applyProtection="1"';
  if (align == null) {
    return locked
        ? '<xf $attributes/>'
        : '<xf $attributes$applied>$protection</xf>';
  }
  final horizontal = align.horizontal;
  final vertical = align.vertical;
  return '<xf $attributes$applied applyAlignment="1"><alignment'
      '${horizontal == null ? '' : ' horizontal="${horizontal.name}"'}'
      '${vertical == null ? '' : ' vertical="${vertical.name}"'}'
      '${align.wrap ? ' wrapText="1"' : ''}/>$protection</xf>';
}
