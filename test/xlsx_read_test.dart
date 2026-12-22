import 'dart:convert';
import 'dart:typed_data';

import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';
import 'package:femtoniq_xlsx/src/read/xlsx_date_reading.dart';
import 'package:femtoniq_xlsx/src/read/xlsx_number_text.dart';
import 'package:test/test.dart';

import 'read_helpers.dart';

XlsxSheetData _sheet(XlsxReadResult<XlsxSheetData> result) => switch (result) {
  XlsxReadSuccess(:final value) => value,
  XlsxReadFailure() => fail('expected a sheet, got $result'),
};

XlsxReadError _error<T>(XlsxReadResult<T> result) => switch (result) {
  XlsxReadSuccess() => fail('expected a failure, got a value'),
  XlsxReadFailure(:final error) => error,
};

XlsxSheetData _read(
  String sheetData, {
  String? sharedStrings,
  String? styles,
  String workbookPr = '',
}) => _sheet(
  decodeXlsxSheet(
    zipOf(
      workbookParts(
        sheetData,
        sharedStrings: sharedStrings,
        styles: styles,
        workbookPr: workbookPr,
      ),
    ),
  ),
);

final class _Collect implements Sink<List<int>> {
  final BytesBuilder bytes = BytesBuilder();

  @override
  void add(List<int> data) => bytes.add(data);

  @override
  void close() {}
}

void main() {
  group('round trip with the writer', () {
    final bytes = encodeXlsx(<XlsxSheet>[
      XlsxSheet(
        name: 'التقرير',
        rightToLeft: true,
        rows: <List<XlsxCell?>>[
          const <XlsxCell?>[XlsxText('الاسم'), XlsxText('المبلغ')],
          <XlsxCell?>[const XlsxText('علي'), XlsxNumber('125000.250')],
          <XlsxCell?>[
            XlsxDate(DateTime(2026, 12, 14)),
            XlsxDateTime(DateTime(2026, 12, 14, 20, 30, 15)),
            null,
            XlsxNumber('-0.5'),
          ],
          const <XlsxCell?>[XlsxFormula('SUM(B2:B2)'), XlsxText('=1+1')],
        ],
      ),
      XlsxSheet(
        name: 'Second',
        rows: <List<XlsxCell?>>[
          const <XlsxCell?>[XlsxText('two')],
        ],
      ),
    ]);

    test('lists the sheets in order', () {
      final result = listXlsxSheets(bytes);
      final sheets = (result as XlsxReadSuccess<List<XlsxSheetInfo>>).value;
      expect(sheets.map((s) => s.name), <String>['التقرير', 'Second']);
      expect(sheets.every((s) => s.isWorksheet && !s.isHidden), isTrue);
    });

    test('reads text, numbers and dates back', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.name, 'التقرير');
      expect(sheet.rows[0], const <XlsxValue?>[
        XlsxTextValue('الاسم'),
        XlsxTextValue('المبلغ'),
      ]);
      expect(sheet.valueAt(1, 1), const XlsxNumberValue('125000.25', ''));
      expect(sheet.valueAt(2, 0), XlsxDateValue(DateTime.utc(2026, 12, 14)));
      expect(
        sheet.valueAt(2, 1),
        XlsxDateTimeValue(DateTime.utc(2026, 12, 14, 20, 30, 15)),
      );
      expect(sheet.valueAt(2, 2), isNull);
      expect(sheet.valueAt(2, 3), const XlsxNumberValue('-0.5', ''));
    });

    test('a formula with no saved result is empty, text stays text', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.valueAt(3, 0), isNull);
      expect(sheet.valueAt(3, 1), const XlsxTextValue('=1+1'));
    });

    test('by name and by index', () {
      expect(
        _sheet(decodeXlsxSheet(bytes, name: 'Second')).rows,
        <List<XlsxValue?>>[
          <XlsxValue?>[const XlsxTextValue('two')],
        ],
      );
      expect(_sheet(decodeXlsxSheet(bytes, index: 1)).name, 'Second');
      expect(
        _error(decodeXlsxSheet(bytes, name: 'Missing')),
        XlsxReadError.sheetNotFound,
      );
      expect(
        _error(decodeXlsxSheet(bytes, index: 2)),
        XlsxReadError.sheetNotFound,
      );
    });

    test('a streamed workbook reads the same', () async {
      final sink = _Collect();
      final writer = XlsxStreamWriter(sink);
      writer.addSheet('S').addRow(<XlsxCell?>[
        const XlsxText('a'),
        XlsxNumber('1'),
      ]);
      await writer.close();
      final sheet = _sheet(decodeXlsxSheet(sink.bytes.takeBytes()));
      expect(sheet.rows.single, <XlsxValue?>[
        const XlsxTextValue('a'),
        const XlsxNumberValue('1', ''),
      ]);
    });
  });

  group('cell types', () {
    test('shared strings, rich text without phonetic guides, and escapes', () {
      final sheet = _read(
        '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c>'
        '<c r="C1" t="s"><v>2</v></c></row>',
        sharedStrings:
            '<si><t>plain</t></si>'
            '<si><r><t>bo</t></r><r><rPr><b/></rPr><t>ld</t></r><rPh><t>x</t></rPh></si>'
            '<si><t>line_x000D_end &amp; &lt;tag&gt; &#1593;</t></si>',
      );
      expect(sheet.rows.single, const <XlsxValue?>[
        XlsxTextValue('plain'),
        XlsxTextValue('bold'),
        XlsxTextValue('line\rend & <tag> ع'),
      ]);
    });

    test('booleans, errors, inline and formula strings, ISO dates', () {
      final sheet = _read(
        '<row r="1"><c r="A1" t="b"><v>1</v></c><c r="B1" t="b"><v>0</v></c>'
        '<c r="C1" t="e"><v>#DIV/0!</v></c>'
        '<c r="D1" t="inlineStr"><is><t>in</t></is></c>'
        '<c r="E1" t="str"><f>A1&amp;""</f><v>TRUE</v></c>'
        '<c r="F1" t="d"><v>2026-03-15</v></c>'
        '<c r="G1" t="d"><v>2026-03-15T14:30:00</v></c></row>',
      );
      expect(sheet.rows.single, <XlsxValue?>[
        const XlsxBoolValue(true),
        const XlsxBoolValue(false),
        const XlsxErrorValue('#DIV/0!'),
        const XlsxTextValue('in'),
        const XlsxTextValue('TRUE'),
        XlsxDateValue(DateTime.utc(2026, 3, 15)),
        XlsxDateTimeValue(DateTime.utc(2026, 3, 15, 14, 30)),
      ]);
    });

    test('a formula error saved as text, as Google Sheets does, is an '
        'error', () {
      final sheet = _read(
        '<row r="1"><c r="A1" t="str"><f>1/0</f><v>#DIV/0!</v></c>'
        '<c r="B1" t="str"><f>NA()</f><v>#N/A</v></c>'
        '<c r="C1" t="str"><v>#DIV/0!</v></c>'
        '<c r="D1" t="str"><f>"#DIV/0"</f><v>#DIV/0</v></c>'
        '<c r="E1" t="str"><f>"x"</f><v>#ERROR!</v></c></row>',
      );
      expect(sheet.rows.single, const <XlsxValue?>[
        XlsxErrorValue('#DIV/0!'),
        XlsxErrorValue('#N/A'),
        XlsxTextValue('#DIV/0!'),
        XlsxTextValue('#DIV/0'),
        XlsxTextValue('#ERROR!'),
      ]);
    });

    test('numbers are plain decimal text, rounded like Excel shows them', () {
      final sheet = _read(
        '<row r="1"><c r="A1"><v>0.30000000000000004</v></c>'
        '<c r="B1"><v>1.5E-3</v></c><c r="C1"><v>1E+20</v></c>'
        '<c r="D1"><v>125000.25</v></c></row>',
      );
      expect(
        sheet.rows.single.map((v) => (v! as XlsxNumberValue).value),
        <String>['0.3', '0.0015', '100000000000000000000', '125000.25'],
      );
      expect(
        (sheet.valueAt(0, 0)! as XlsxNumberValue).raw,
        '0.30000000000000004',
      );
    });

    test('a date format turns a number into a date, by style', () {
      final sheet = _read(
        '<row r="1"><c r="A1" s="1"><v>46096</v></c>'
        '<c r="B1" s="2"><v>46096.5</v></c><c r="C1" s="3"><v>46096</v></c>'
        '<c r="D1" s="4"><v>1.5</v></c></row>',
        styles:
            '<numFmts count="2"><numFmt numFmtId="164" formatCode="dd/mm/yyyy"/>'
            '<numFmt numFmtId="165" formatCode="[h]:mm"/></numFmts>'
            '<cellXfs count="5"><xf numFmtId="0"/><xf numFmtId="164"/>'
            '<xf numFmtId="22"/><xf numFmtId="3"/><xf numFmtId="165"/></cellXfs>',
      );
      expect(sheet.rows.single, <XlsxValue?>[
        XlsxDateValue(DateTime.utc(2026, 3, 15)),
        XlsxDateTimeValue(DateTime.utc(2026, 3, 15, 12)),
        const XlsxNumberValue('46096', ''),
        const XlsxNumberValue('1.5', ''),
      ]);
    });

    test('the 1904 date system', () {
      final sheet = _read(
        '<row r="1"><c r="A1" s="1"><v>0</v></c></row>',
        styles: '<cellXfs><xf numFmtId="0"/><xf numFmtId="14"/></cellXfs>',
        workbookPr: '<workbookPr date1904="1"/>',
      );
      expect(sheet.valueAt(0, 0), XlsxDateValue(DateTime.utc(1904)));
    });

    test('cells and rows without references, and gaps', () {
      final sheet = _read(
        '<row><c><v>1</v></c><c><v>2</v></c></row>'
        '<row r="4"><c r="C4"><v>3</v></c></row>'
        '<row r="9"><c r="A9" s="0"/></row>',
      );
      expect(sheet.rows.length, 4);
      expect(sheet.rows[0], const <XlsxValue?>[
        XlsxNumberValue('1', ''),
        XlsxNumberValue('2', ''),
      ]);
      expect(sheet.rows[1], isEmpty);
      expect(sheet.rows[3], const <XlsxValue?>[
        null,
        null,
        XlsxNumberValue('3', ''),
      ]);
    });

    test('a namespace prefix such as x: is read', () {
      final parts = workbookParts('')
        ..['xl/worksheets/sheet1.xml'] = utf8.encode(
          '<x:worksheet xmlns:x="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
          '<x:sheetData><x:row r="1"><x:c r="A1" t="inlineStr"><x:is><x:t>p</x:t>'
          '</x:is></x:c></x:row></x:sheetData></x:worksheet>',
        );
      expect(
        _sheet(decodeXlsxSheet(zipOf(parts))).valueAt(0, 0),
        const XlsxTextValue('p'),
      );
    });

    test('hidden and chart sheets are listed', () {
      final parts = workbookParts('')
        ..['xl/workbook.xml'] = utf8.encode(
          '<workbook xmlns:r="r"><sheets>'
          '<sheet name="A" sheetId="1" r:id="rId1" state="hidden"/>'
          '<sheet name="Chart" sheetId="2" r:id="rId9"/></sheets></workbook>',
        )
        ..['xl/_rels/workbook.xml.rels'] = utf8.encode(
          '<Relationships>'
          '<Relationship Id="rId1" Type="x/worksheet" Target="worksheets/sheet1.xml"/>'
          '<Relationship Id="rId9" Type="x/chartsheet" Target="/xl/chartsheets/c.xml"/>'
          '</Relationships>',
        );
      final bytes = zipOf(parts);
      final sheets =
          (listXlsxSheets(bytes) as XlsxReadSuccess<List<XlsxSheetInfo>>).value;
      expect(sheets[0].isHidden, isTrue);
      expect(sheets[1].isWorksheet, isFalse);
      expect(
        _error(decodeXlsxSheet(bytes, name: 'Chart')),
        XlsxReadError.unsupported,
      );
    });
  });

  group('files that are not, or no longer, workbooks', () {
    final good = zipOf(
      workbookParts('<row r="1"><c r="A1"><v>1</v></c></row>'),
    );

    XlsxReadError errorOf(List<int> bytes) =>
        _error(decodeXlsxSheet(Uint8List.fromList(bytes)));

    test('not a zip', () {
      expect(
        errorOf(utf8.encode('name,amount\nAli,5\n')),
        XlsxReadError.notXlsx,
      );
      expect(errorOf(const <int>[]), XlsxReadError.notXlsx);
    });

    test('an old .xls or a file with a password', () {
      expect(
        errorOf(<int>[0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, 0, 0]),
        XlsxReadError.legacyOrEncrypted,
      );
      expect(
        errorOf(zipOf(workbookParts(''), flags: 1)),
        XlsxReadError.legacyOrEncrypted,
      );
    });

    test('a zip of something else', () {
      expect(
        errorOf(zipOf(<String, List<int>>{'a.txt': utf8.encode('hello')})),
        XlsxReadError.notXlsx,
      );
    });

    test('cut short', () {
      expect(errorOf(good.sublist(0, good.length ~/ 2)), XlsxReadError.damaged);
    });

    test('a checksum or size that does not match', () {
      expect(
        errorOf(zipOf(workbookParts(''), crcOf: (_, crc) => crc ^ 1)),
        XlsxReadError.damaged,
      );
      expect(
        errorOf(zipOf(workbookParts(''), sizeOf: (_, size) => size + 1)),
        XlsxReadError.damaged,
      );
    });

    test('XML that does not close, or a document type', () {
      expect(
        errorOf(zipOf(workbookParts('<row r="1">'))),
        XlsxReadError.damaged,
      );
      final withDoctype = workbookParts('')
        ..['xl/worksheets/sheet1.xml'] = utf8.encode(
          '<!DOCTYPE x [<!ENTITY a "aaaaaaaaaa">]><worksheet><sheetData>'
          '</sheetData></worksheet>',
        );
      expect(errorOf(zipOf(withDoctype)), XlsxReadError.damaged);
    });

    test('a shared string that is not there', () {
      expect(
        errorOf(zipOf(workbookParts('<row><c t="s"><v>3</v></c></row>'))),
        XlsxReadError.damaged,
      );
    });

    test('a compression this package does not read', () {
      expect(
        errorOf(zipOf(workbookParts(''), deflate: false, method: 12)),
        XlsxReadError.unsupported,
      );
    });
  });

  group('limits', () {
    test('a zip bomb stops at the ratio, before it fills the memory', () {
      final parts = workbookParts('')
        ..['xl/worksheets/sheet1.xml'] = <int>[
          ...utf8.encode('<worksheet><sheetData>'),
          ...List<int>.filled(30 * 1024 * 1024, 0x20),
          ...utf8.encode('</sheetData></worksheet>'),
        ];
      expect(_error(decodeXlsxSheet(zipOf(parts))), XlsxReadError.tooLarge);
    });

    test('file size and unpacked size', () {
      final bytes = zipOf(workbookParts('<row><c><v>1</v></c></row>'));
      expect(
        _error(
          decodeXlsxSheet(
            bytes,
            limits: XlsxReadLimits(maxFileBytes: bytes.length - 1),
          ),
        ),
        XlsxReadError.tooLarge,
      );
      expect(
        _error(
          decodeXlsxSheet(
            bytes,
            limits: const XlsxReadLimits(maxUnpackedBytes: 100),
          ),
        ),
        XlsxReadError.tooLarge,
      );
      expect(
        decodeXlsxSheet(
          bytes,
          limits: XlsxReadLimits(maxFileBytes: bytes.length),
        ),
        isA<XlsxReadSuccess<XlsxSheetData>>(),
      );
    });

    test('rows and columns, counted to the last filled cell', () {
      final bytes = zipOf(
        workbookParts(
          '<row r="1"><c r="A1"><v>1</v></c><c r="C1"><v>1</v></c></row>'
          '<row r="3"><c r="A3"><v>1</v></c></row>'
          '<row r="9"><c r="Z9" s="1"/></row>',
        ),
      );
      const fits = XlsxReadLimits(maxRows: 3, maxColumns: 3);
      expect(
        decodeXlsxSheet(bytes, limits: fits),
        isA<XlsxReadSuccess<XlsxSheetData>>(),
      );
      expect(
        _error(
          decodeXlsxSheet(bytes, limits: const XlsxReadLimits(maxRows: 2)),
        ),
        XlsxReadError.tooManyRows,
      );
      expect(
        _error(
          decodeXlsxSheet(bytes, limits: const XlsxReadLimits(maxColumns: 2)),
        ),
        XlsxReadError.tooManyColumns,
      );
    });

    test('wrong arguments throw', () {
      final bytes = zipOf(workbookParts(''));
      expect(
        () => decodeXlsxSheet(bytes, index: 0, name: 'Data'),
        throwsArgumentError,
      );
      expect(() => decodeXlsxSheet(bytes, index: -1), throwsArgumentError);
      expect(
        () => decodeXlsxSheet(bytes, limits: const XlsxReadLimits(maxRows: 0)),
        throwsArgumentError,
      );
      expect(
        () => listXlsxSheets(
          bytes,
          limits: const XlsxReadLimits(
            maxRows: XlsxReadLimits.excelMaxRows + 1,
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  group('plainDecimal', () {
    test('exponents, signs and rounding', () {
      expect(plainDecimal('1.5E-3'), '0.0015');
      expect(plainDecimal('-2.5e2'), '-250');
      expect(plainDecimal('0.000'), '0');
      expect(plainDecimal('-0'), '0');
      expect(plainDecimal('4.4999999999999996'), '4.5');
      expect(plainDecimal('9.99999999999999999'), '10');
      expect(plainDecimal('123456789012345678'), '123456789012346000');
      expect(plainDecimal('abc'), isNull);
      expect(plainDecimal('.'), isNull);
    });
  });

  group('number formats', () {
    test('custom codes', () {
      expect(customKind('dd/mm/yyyy'), NumberKind.date);
      expect(customKind('[\$-409]d-mmm-yy;@'), NumberKind.date);
      expect(customKind('yyyy-mm-dd hh:mm'), NumberKind.dateTime);
      expect(customKind('h:mm AM/PM'), NumberKind.dateTime);
      expect(customKind('[h]:mm:ss'), NumberKind.number);
      expect(customKind('#,##0 "IQD"'), NumberKind.number);
      expect(customKind('0.00E+00'), NumberKind.number);
      expect(customKind('"day" 0'), NumberKind.number);
      expect(customKind('General'), NumberKind.number);
      expect(customKind('[Red]#,##0;[Blue]-#,##0'), NumberKind.number);
    });

    test('serial days', () {
      expect(dateOfSerial('61', date1904: false), DateTime.utc(1900, 3, 1));
      expect(dateOfSerial('59', date1904: false), DateTime.utc(1900, 2, 28));
      expect(dateOfSerial('60', date1904: false), isNull);
      expect(dateOfSerial('0.5', date1904: false), isNull);
      expect(
        dateOfSerial('2958465', date1904: false),
        DateTime.utc(9999, 12, 31),
      );
      expect(dateOfSerial('2958466', date1904: false), isNull);
      expect(
        dateOfSerial('46096.999999999', date1904: false),
        DateTime.utc(2026, 3, 16),
      );
    });
  });
}
