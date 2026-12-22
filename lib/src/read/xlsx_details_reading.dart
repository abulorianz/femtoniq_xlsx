/// The styles and comments of a workbook, read into the types the writer
/// takes, so a sheet that is read can be written again in the same shape.
library;

import '../xlsx_comment.dart';
import '../xlsx_format.dart';
import '../xlsx_style.dart';
import 'xlsx_xml_reader.dart';

/// Excel's built-in number formats that have a fixed code. 0, General, is
/// the default and reads as no format.
const Map<int, String> _builtInCodes = <int, String>{
  1: '0',
  2: '0.00',
  3: '#,##0',
  4: '#,##0.00',
  9: '0%',
  10: '0.00%',
  11: '0.00E+00',
  12: '# ?/?',
  13: '# ??/??',
  14: 'mm-dd-yy',
  15: 'd-mmm-yy',
  16: 'd-mmm',
  17: 'mmm-yy',
  18: 'h:mm AM/PM',
  19: 'h:mm:ss AM/PM',
  20: 'h:mm',
  21: 'h:mm:ss',
  22: 'm/d/yy h:mm',
  37: '#,##0 ;(#,##0)',
  38: '#,##0 ;[Red](#,##0)',
  39: '#,##0.00;(#,##0.00)',
  40: '#,##0.00;[Red](#,##0.00)',
  45: 'mm:ss',
  46: '[h]:mm:ss',
  47: 'mmss.0',
  48: '##0.0E+0',
  49: '@',
};

typedef _Font = ({
  bool bold,
  bool italic,
  bool underline,
  double size,
  String name,
  XlsxColor? color,
});

typedef _Border = ({
  XlsxLine? left,
  XlsxLine? right,
  XlsxLine? top,
  XlsxLine? bottom,
  XlsxColor? color,
});

/// The style of each cell format (`xf` of `cellXfs`) in `styles.xml`, by
/// its index. A format that changes nothing from the default is `null`.
///
/// Colors are read when the file gives them as RGB; theme and indexed
/// colors read as `null`.
List<XlsxStyle?> readCellStyles(XlsxXmlReader xml) {
  final codes = <int, String>{};
  final fonts = <_Font>[];
  final fills = <XlsxColor?>[];
  final borders = <_Border>[];
  final styles = <XlsxStyle?>[];
  while (true) {
    final event = xml.next();
    if (event == XmlEvent.done) return styles;
    if (event != XmlEvent.start) continue;
    switch (xml.name) {
      case 'numFmt':
        final id = int.tryParse(xml.attribute('numFmtId') ?? '');
        final code = xml.attribute('formatCode');
        if (id != null && code != null && code.isNotEmpty) codes[id] = code;
      case 'fonts':
        _readList(xml, 'font', () => fonts.add(_font(xml)));
      case 'fills':
        _readList(xml, 'fill', () => fills.add(_fill(xml)));
      case 'borders':
        _readList(xml, 'border', () => borders.add(_border(xml)));
      case 'cellXfs':
        _readList(
          xml,
          'xf',
          () => styles.add(_style(xml, codes, fonts, fills, borders)),
        );
      case 'cellStyleXfs' || 'dxfs' || 'cellStyles' || 'extLst':
        xml.skipElement();
    }
  }
}

/// Calls [each] for every [child] of the element just opened, with the
/// child just opened, and skips anything else in it.
void _readList(XlsxXmlReader xml, String child, void Function() each) {
  if (xml.isEmpty) {
    xml.next();
    return;
  }
  final end = xml.depth - 1;
  while (true) {
    final event = xml.next();
    if (event == XmlEvent.end && xml.depth == end) return;
    if (event != XmlEvent.start) continue;
    if (xml.name == child) {
      each();
    } else {
      xml.skipElement();
    }
  }
}

/// The children of the element just opened, each read by [each] from its
/// start, to the element's end.
void _children(XlsxXmlReader xml, void Function(String name) each) {
  if (xml.isEmpty) {
    xml.next();
    return;
  }
  final end = xml.depth - 1;
  while (true) {
    final event = xml.next();
    if (event == XmlEvent.end && xml.depth == end) return;
    if (event == XmlEvent.start) each(xml.name);
  }
}

/// `true` unless the attribute `val` says `0` or `false`.
bool _on(XlsxXmlReader xml) {
  final value = xml.attribute('val');
  return value != '0' && value != 'false';
}

/// The RGB of a color element just opened, or `null` for a theme or
/// indexed color.
XlsxColor? _rgb(XlsxXmlReader xml) {
  final text = xml.attribute('rgb');
  if (text == null || (text.length != 8 && text.length != 6)) return null;
  final value = int.tryParse(text, radix: 16);
  if (value == null) return null;
  return XlsxColor(value & 0xFFFFFF);
}

_Font _font(XlsxXmlReader xml) {
  var bold = false;
  var italic = false;
  var underline = false;
  var size = 11.0;
  var name = 'Calibri';
  XlsxColor? color;
  _children(xml, (child) {
    switch (child) {
      case 'b':
        bold = _on(xml);
      case 'i':
        italic = _on(xml);
      case 'u':
        underline = xml.attribute('val') != 'none';
      case 'sz':
        size = double.tryParse(xml.attribute('val') ?? '') ?? size;
      case 'name':
        final value = xml.attribute('val');
        if (value != null && value.isNotEmpty) name = value;
      case 'color':
        color = _rgb(xml);
    }
  });
  return (
    bold: bold,
    italic: italic,
    underline: underline,
    size: size,
    name: name,
    color: color,
  );
}

/// The color of a solid fill, or `null` for none, a pattern or a gradient.
XlsxColor? _fill(XlsxXmlReader xml) {
  XlsxColor? color;
  var solid = false;
  _children(xml, (child) {
    if (child == 'patternFill') {
      solid = xml.attribute('patternType') == 'solid';
    } else if (child == 'fgColor' && solid) {
      color = _rgb(xml);
    }
  });
  return solid ? color : null;
}

/// The line of a border side, from its `style`. Lines the writer has no
/// name for read as the nearest it has.
XlsxLine? _line(String? style) => switch (style) {
  null || 'none' => null,
  'thin' || 'hair' => XlsxLine.thin,
  'medium' => XlsxLine.medium,
  'thick' => XlsxLine.thick,
  'dotted' => XlsxLine.dotted,
  'double' => XlsxLine.doubled,
  _ => XlsxLine.dashed,
};

_Border _border(XlsxXmlReader xml) {
  XlsxLine? left;
  XlsxLine? right;
  XlsxLine? top;
  XlsxLine? bottom;
  XlsxColor? color;
  var side = '';
  _children(xml, (child) {
    switch (child) {
      case 'left' || 'start':
        left = _line(xml.attribute('style'));
        side = 'left';
      case 'right' || 'end':
        right = _line(xml.attribute('style'));
        side = 'right';
      case 'top':
        top = _line(xml.attribute('style'));
        side = 'top';
      case 'bottom':
        bottom = _line(xml.attribute('style'));
        side = 'bottom';
      case 'diagonal':
        side = '';
      case 'color' when side.isNotEmpty:
        color ??= _rgb(xml);
    }
  });
  return (left: left, right: right, top: top, bottom: bottom, color: color);
}

XlsxStyle? _style(
  XlsxXmlReader xml,
  Map<int, String> codes,
  List<_Font> fonts,
  List<XlsxColor?> fills,
  List<_Border> borders,
) {
  int index(String name) => int.tryParse(xml.attribute(name) ?? '0') ?? 0;
  final fontId = index('fontId');
  final fillId = index('fillId');
  final borderId = index('borderId');
  final formatId = index('numFmtId');

  XlsxFont? font;
  if (fontId > 0 && fontId < fonts.length) {
    final f = fonts[fontId];
    font = XlsxFont(
      bold: f.bold,
      italic: f.italic,
      underline: f.underline,
      size: f.size,
      name: f.name,
      color: f.color,
    );
  }
  final fill = fillId < fills.length ? fills[fillId] : null;
  XlsxBorder? border;
  if (borderId > 0 && borderId < borders.length) {
    final b = borders[borderId];
    if (b.left != null ||
        b.right != null ||
        b.top != null ||
        b.bottom != null) {
      border = XlsxBorder(
        left: b.left,
        right: b.right,
        top: b.top,
        bottom: b.bottom,
        color: b.color,
      );
    }
  }
  final code = codes[formatId] ?? _builtInCodes[formatId];
  final format = code == null || code == 'General'
      ? null
      : XlsxFormat.custom(code);

  XlsxAlign? align;
  var locked = true;
  _children(xml, (child) {
    if (child == 'alignment') {
      final horizontal = switch (xml.attribute('horizontal')) {
        'left' => XlsxHorizontal.left,
        'center' => XlsxHorizontal.center,
        'right' => XlsxHorizontal.right,
        'justify' => XlsxHorizontal.justify,
        _ => null,
      };
      final vertical = switch (xml.attribute('vertical')) {
        'top' => XlsxVertical.top,
        'center' => XlsxVertical.center,
        'bottom' => XlsxVertical.bottom,
        _ => null,
      };
      final wrap = xml.attribute('wrapText');
      final wraps = wrap == '1' || wrap == 'true';
      // Bottom is where Excel puts content anyway.
      final down = vertical == XlsxVertical.bottom ? null : vertical;
      if (horizontal != null || down != null || wraps) {
        align = XlsxAlign(horizontal: horizontal, vertical: down, wrap: wraps);
      }
    } else if (child == 'protection') {
      final value = xml.attribute('locked');
      locked = value != '0' && value != 'false';
    }
  });

  if (font == null &&
      fill == null &&
      border == null &&
      align == null &&
      format == null &&
      locked) {
    return null;
  }
  return XlsxStyle(
    font: font,
    fill: fill,
    border: border,
    align: align,
    format: format,
    locked: locked,
  );
}

/// The notes of a `commentsN.xml` part. A threaded comment of Excel 365
/// reads as the plain note Excel saves beside it.
List<XlsxComment> readComments(
  XlsxXmlReader xml,
  String Function(XlsxXmlReader xml) richText,
) {
  final authors = <String>[];
  final comments = <XlsxComment>[];
  while (true) {
    final event = xml.next();
    if (event == XmlEvent.done) return comments;
    if (event != XmlEvent.start) continue;
    switch (xml.name) {
      case 'author':
        authors.add(xml.readText());
      case 'comment':
        final cell = xml.attribute('ref') ?? '';
        final authorId = int.tryParse(xml.attribute('authorId') ?? '');
        var text = '';
        _children(xml, (child) {
          if (child == 'text') {
            text = richText(xml);
          } else {
            xml.skipElement();
          }
        });
        comments.add(
          XlsxComment(
            cell,
            text,
            author:
                authorId != null && authorId >= 0 && authorId < authors.length
                ? authors[authorId]
                : '',
          ),
        );
    }
  }
}
