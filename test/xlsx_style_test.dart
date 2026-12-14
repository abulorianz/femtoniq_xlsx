import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:test/test.dart';

/// The first sheet and the style sheet of a one-sheet workbook.
(String, String) _encode(
  List<XlsxCell?> row, {
  Map<int, XlsxStyle> rowStyles = const <int, XlsxStyle>{},
  Set<int> boldRows = const <int>{},
}) {
  final bytes = encodeXlsx(<XlsxSheet>[
    XlsxSheet(
      name: 'a',
      rows: <List<XlsxCell?>>[row],
      rowStyles: rowStyles,
      // ignore: deprecated_member_use_from_same_package
      boldRows: boldRows,
    ),
  ]);
  final parts = <String, String>{
    for (final file in ZipDecoder().decodeBytes(bytes))
      file.name: utf8.decode(file.content as List<int>),
  };
  return (parts['xl/worksheets/sheet1.xml']!, parts['xl/styles.xml']!);
}

/// The `s` attribute of the cell at [reference].
int _styleOf(String sheet, String reference) => int.parse(
  RegExp('r="$reference" s="([0-9]+)"').firstMatch(sheet)!.group(1)!,
);

/// The `<xf>` in `cellXfs` that the cell at [reference] points to.
String _xf(String sheet, String styles, String reference) {
  final cells = styles.split('<cellXfs')[1].split('</cellXfs>')[0];
  return RegExp(
    r'<xf [^>]*?(/>|>.*?</xf>)',
  ).allMatches(cells).elementAt(_styleOf(sheet, reference)).group(0)!;
}

void main() {
  test('font, fill, border and alignment are written and referred to', () {
    final (sheet, styles) = _encode(const <XlsxCell?>[
      XlsxText(
        'x',
        style: XlsxStyle(
          font: XlsxFont(
            bold: true,
            italic: true,
            underline: true,
            size: 12.5,
            name: 'Arial',
            color: XlsxColor(0x0000FF),
          ),
          fill: XlsxColor(0x1F4E78),
          border: XlsxBorder(
            bottom: XlsxLine.doubled,
            color: XlsxColor(0xFF0000),
          ),
          align: XlsxAlign(
            horizontal: XlsxHorizontal.center,
            vertical: XlsxVertical.top,
            wrap: true,
          ),
        ),
      ),
    ]);
    expect(
      styles,
      contains(
        '<font><b/><i/><u/><sz val="12.5"/><color rgb="FF0000FF"/>'
        '<name val="Arial"/></font>',
      ),
    );
    expect(styles, contains('<fgColor rgb="FF1F4E78"/>'));
    expect(
      styles,
      contains('<bottom style="double"><color rgb="FFFF0000"/></bottom>'),
    );
    final xf = _xf(sheet, styles, 'A1');
    expect(xf, contains('fontId="1" fillId="2" borderId="1"'));
    expect(
      xf,
      contains('<alignment horizontal="center" vertical="top" wrapText="1"/>'),
    );
  });

  test('equal styles are written once', () {
    // Not const, so the two are equal without being the same object.
    XlsxStyle red() => XlsxStyle(fill: XlsxColor(int.parse('16711680')));
    final (sheet, styles) = _encode(<XlsxCell?>[
      XlsxText('x', style: red()),
      XlsxText('y', style: red()),
    ]);
    expect(_styleOf(sheet, 'A1'), _styleOf(sheet, 'B1'));
    expect(styles, contains('<fills count="3">'));
    expect(styles, contains('<cellXfs count="2">'));
  });

  test('a cell style replaces the row style, which skips empty cells', () {
    final (sheet, styles) = _encode(
      const <XlsxCell?>[
        XlsxText('row'),
        XlsxText('own', style: XlsxStyle(font: XlsxFont(italic: true))),
        null,
      ],
      rowStyles: const <int, XlsxStyle>{
        0: XlsxStyle(fill: XlsxColor(0x00FF00)),
      },
    );
    expect(_xf(sheet, styles, 'A1'), contains('fontId="0" fillId="2"'));
    expect(_xf(sheet, styles, 'B1'), contains('fontId="1" fillId="0"'));
    expect(sheet, isNot(contains('r="C1"')));
  });

  test('boldRows still works, and a row style wins over it', () {
    final (bold, boldStyles) = _encode(
      const <XlsxCell?>[XlsxText('x')],
      boldRows: const <int>{0},
    );
    expect(boldStyles, contains('<font><b/>'));
    expect(_xf(bold, boldStyles, 'A1'), contains('fontId="1"'));

    final (_, styled) = _encode(
      const <XlsxCell?>[XlsxText('x')],
      boldRows: const <int>{0},
      rowStyles: const <int, XlsxStyle>{0: XlsxStyle()},
    );
    expect(styled, isNot(contains('<b/>')));
  });

  test('number formats use built-in ids or are declared once', () {
    const iqd = XlsxStyle(format: XlsxFormat.custom('#,##0 "IQD"'));
    final (sheet, styles) = _encode(<XlsxCell?>[
      XlsxNumber('0.15', style: const XlsxStyle(format: XlsxFormat.percent())),
      XlsxNumber('5', style: iqd),
      XlsxNumber('6', style: iqd),
      XlsxNumber(
        '7',
        style: const XlsxStyle(
          format: XlsxFormat.number(decimals: 3, thousands: false),
        ),
      ),
      XlsxNumber('8.5', style: const XlsxStyle(format: XlsxFormat.general)),
    ]);
    expect(_xf(sheet, styles, 'A1'), contains('numFmtId="9"'));
    expect(_xf(sheet, styles, 'B1'), contains('numFmtId="164"'));
    expect(_styleOf(sheet, 'C1'), _styleOf(sheet, 'B1'));
    expect(
      styles,
      contains('numFmtId="164" formatCode="#,##0 &quot;IQD&quot;"'),
    );
    expect(styles, contains('numFmtId="165" formatCode="0.000"'));
    expect(_xf(sheet, styles, 'E1'), contains('numFmtId="0"'));
    expect(sheet, contains('<v>0.15</v>'));
  });

  test('a styled number without a format keeps its own decimals', () {
    final (sheet, styles) = _encode(<XlsxCell?>[
      XlsxNumber('1.500', style: const XlsxStyle(font: XlsxFont(bold: true))),
    ]);
    expect(styles, contains('formatCode="#,##0.000"'));
    expect(_xf(sheet, styles, 'A1'), contains('numFmtId="164" fontId="1"'));
  });

  test('the text format stores a number as text', () {
    final (sheet, styles) = _encode(<XlsxCell?>[
      XlsxNumber('10.50', style: const XlsxStyle(format: XlsxFormat.text)),
    ]);
    expect(sheet, contains('t="inlineStr"'));
    expect(sheet, contains('>10.50</t>'));
    expect(_xf(sheet, styles, 'A1'), contains('numFmtId="49"'));
  });

  test('values Excel cannot hold are refused', () {
    for (final style in const <XlsxStyle>[
      XlsxStyle(fill: XlsxColor(-1)),
      XlsxStyle(fill: XlsxColor(0x1000000)),
      XlsxStyle(font: XlsxFont(color: XlsxColor(0x1000000))),
      XlsxStyle(border: XlsxBorder(color: XlsxColor(-1))),
      XlsxStyle(font: XlsxFont(size: 0)),
      XlsxStyle(font: XlsxFont(size: 410)),
      XlsxStyle(font: XlsxFont(size: double.nan)),
      XlsxStyle(font: XlsxFont(name: '')),
      XlsxStyle(format: XlsxFormat.number(decimals: 31)),
      XlsxStyle(format: XlsxFormat.percent(decimals: -1)),
      XlsxStyle(format: XlsxFormat.custom('')),
    ]) {
      expect(
        () => _encode(<XlsxCell?>[XlsxNumber('1', style: style)]),
        throwsArgumentError,
      );
    }
  });
}
