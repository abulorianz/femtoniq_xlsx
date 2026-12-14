import 'xlsx_format.dart';

/// An opaque color given as `0xRRGGBB`.
final class XlsxColor {
  const XlsxColor(this.rgb);

  final int rgb;

  @override
  bool operator ==(Object other) => other is XlsxColor && other.rgb == rgb;

  @override
  int get hashCode => rgb.hashCode;
}

/// The font of a cell. The default is the plain workbook font.
final class XlsxFont {
  const XlsxFont({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.size = 11,
    this.name = 'Calibri',
    this.color,
  });

  final bool bold;
  final bool italic;
  final bool underline;

  /// In points, 1 to 409.
  final double size;

  /// 1 to 31 characters.
  final String name;

  final XlsxColor? color;

  @override
  bool operator ==(Object other) =>
      other is XlsxFont &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.size == size &&
      other.name == name &&
      other.color == color;

  @override
  int get hashCode => Object.hash(bold, italic, underline, size, name, color);
}

/// The line drawn on one side of a cell.
enum XlsxLine { thin, medium, thick, dashed, dotted, doubled }

/// The borders of a cell, all sides drawn in one [color].
final class XlsxBorder {
  const XlsxBorder({this.left, this.right, this.top, this.bottom, this.color});

  /// The same [line] on all four sides.
  const XlsxBorder.all(XlsxLine line, {this.color})
    : left = line,
      right = line,
      top = line,
      bottom = line;

  final XlsxLine? left;
  final XlsxLine? right;
  final XlsxLine? top;
  final XlsxLine? bottom;

  /// Black when `null`.
  final XlsxColor? color;

  @override
  bool operator ==(Object other) =>
      other is XlsxBorder &&
      other.left == left &&
      other.right == right &&
      other.top == top &&
      other.bottom == bottom &&
      other.color == color;

  @override
  int get hashCode => Object.hash(left, right, top, bottom, color);
}

/// Where the content sits across the cell. `left` and `right` are physical
/// sides, also on a right-to-left sheet.
enum XlsxHorizontal { left, center, right, justify }

/// Where the content sits down the cell.
enum XlsxVertical { top, center, bottom }

final class XlsxAlign {
  const XlsxAlign({this.horizontal, this.vertical, this.wrap = false});

  final XlsxHorizontal? horizontal;
  final XlsxVertical? vertical;

  /// Breaks long text into lines inside the cell.
  final bool wrap;

  @override
  bool operator ==(Object other) =>
      other is XlsxAlign &&
      other.horizontal == horizontal &&
      other.vertical == vertical &&
      other.wrap == wrap;

  @override
  int get hashCode => Object.hash(horizontal, vertical, wrap);
}

/// How a cell looks. What is left `null` keeps the default.
///
/// The style of a cell replaces the style of its row; they are not merged.
final class XlsxStyle {
  const XlsxStyle({
    this.font,
    this.fill,
    this.border,
    this.align,
    this.format,
    this.locked = true,
  });

  final XlsxFont? font;

  /// The background color.
  final XlsxColor? fill;

  final XlsxBorder? border;
  final XlsxAlign? align;

  /// How a number is shown. When `null`, a number keeps its own decimals
  /// with thousands separators.
  final XlsxFormat? format;

  /// Whether the cell cannot be edited when its sheet is protected.
  final bool locked;

  @override
  bool operator ==(Object other) =>
      other is XlsxStyle &&
      other.font == font &&
      other.fill == fill &&
      other.border == border &&
      other.align == align &&
      other.format == format &&
      other.locked == locked;

  @override
  int get hashCode => Object.hash(font, fill, border, align, format, locked);
}
