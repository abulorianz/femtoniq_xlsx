import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';
import 'package:test/test.dart';

import 'real_files/excel_desktop.dart';
import 'real_files/google_sheets.dart';
import 'real_files/libreoffice_calc.dart';

XlsxSheetData _sheet(XlsxReadResult<XlsxSheetData> result) => switch (result) {
  XlsxReadSuccess(:final value) => value,
  XlsxReadFailure() => fail('expected a sheet, got $result'),
};

void main() {
  group('a workbook saved by LibreOffice Calc', () {
    final bytes = libreOfficeWorkbook;

    test('lists its sheets, the hidden one marked', () {
      final result = listXlsxSheets(bytes);
      final sheets = (result as XlsxReadSuccess<List<XlsxSheetInfo>>).value;
      expect(sheets.map((s) => s.name), <String>['Data', 'Hidden', 'عربي']);
      expect(sheets.map((s) => s.isHidden), <bool>[false, true, false]);
      expect(sheets.every((s) => s.isWorksheet), isTrue);
    });

    test('reads text as it was typed', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.valueAt(1, 0), const XlsxTextValue('مرحبا بالعالم'));
      expect(sheet.valueAt(2, 0), const XlsxTextValue('Line one\nline two'));
      expect(sheet.valueAt(3, 0), const XlsxTextValue('  spaces  '));
      expect(sheet.valueAt(4, 0), const XlsxTextValue('emoji 😀'));
    });

    test('reads numbers as exact decimal text', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.valueAt(1, 1), const XlsxNumberValue('1250.75', ''));
      expect(sheet.valueAt(2, 1), const XlsxNumberValue('0.3', ''));
      expect(sheet.valueAt(3, 1), const XlsxNumberValue('-0.0015', ''));
      expect(
        sheet.valueAt(4, 1),
        const XlsxNumberValue('123456789012346000', ''),
      );
      expect(sheet.valueAt(6, 0), const XlsxNumberValue('0.25', ''));
      expect(sheet.valueAt(6, 1), const XlsxNumberValue('1251.0485', ''));
      expect(sheet.valueAt(6, 2), const XlsxNumberValue('1234.5', ''));
    });

    test('reads dates and date-times; a time alone and a duration stay '
        'numbers', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.valueAt(1, 2), XlsxDateValue(DateTime.utc(2025, 12, 9)));
      expect(
        sheet.valueAt(2, 2),
        XlsxDateTimeValue(DateTime.utc(2025, 12, 9, 12)),
      );
      expect(sheet.valueAt(3, 2), const XlsxNumberValue('0.75', ''));
      expect(sheet.valueAt(4, 2), const XlsxNumberValue('1.5', ''));
    });

    test('reads formula results: an error, a boolean and text', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.valueAt(5, 0), const XlsxErrorValue('#DIV/0!'));
      expect(sheet.valueAt(5, 1), const XlsxBoolValue(true));
      expect(sheet.valueAt(5, 2), const XlsxTextValue('مرحبا بالعالم!'));
    });

    test('keeps the gap before the last row', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.rows, hasLength(9));
      expect(sheet.rows[7], isEmpty);
      expect(sheet.rows[8], const <XlsxValue?>[
        null,
        null,
        null,
        null,
        XlsxTextValue('after a gap'),
      ]);
    });

    test('reads the hidden sheet and the sheet with an Arabic name', () {
      expect(
        _sheet(decodeXlsxSheet(bytes, name: 'Hidden')).rows,
        const <List<XlsxValue?>>[
          <XlsxValue?>[XlsxTextValue('secret')],
        ],
      );
      expect(
        _sheet(decodeXlsxSheet(bytes, name: 'عربي')).rows,
        const <List<XlsxValue?>>[
          <XlsxValue?>[XlsxTextValue('نص'), XlsxNumberValue('3', '')],
        ],
      );
    });
  });

  group('a workbook made in Google Sheets', () {
    final bytes = googleSheetsWorkbook;

    test('lists its sheets, the hidden one marked', () {
      final result = listXlsxSheets(bytes);
      final sheets = (result as XlsxReadSuccess<List<XlsxSheetInfo>>).value;
      expect(sheets.map((s) => s.name), <String>['Sheet1', 'Sheet2']);
      expect(sheets.map((s) => s.isHidden), <bool>[false, true]);
    });

    test('reads every value, the formula error as an error', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.rows, <List<XlsxValue?>>[
        const <XlsxValue?>[
          XlsxTextValue('Name'),
          XlsxTextValue('Amount'),
          XlsxTextValue('Date'),
        ],
        <XlsxValue?>[
          const XlsxTextValue(' بالعالم'),
          const XlsxNumberValue('1250.75', ''),
          XlsxDateValue(DateTime.utc(2025, 12, 9)),
        ],
        <XlsxValue?>[
          const XlsxTextValue('emoji 😀'),
          const XlsxNumberValue('0.3', ''),
          XlsxDateTimeValue(DateTime.utc(2025, 12, 9, 12)),
        ],
        const <XlsxValue?>[
          XlsxBoolValue(true),
          XlsxErrorValue('#DIV/0!'),
          XlsxNumberValue('0.75', ''),
        ],
        const <XlsxValue?>[
          XlsxNumberValue('-0.0015', ''),
          XlsxNumberValue('0.25', ''),
          XlsxTextValue(' بالعالم!'),
        ],
      ]);
      expect(
        _sheet(decodeXlsxSheet(bytes, name: 'Sheet2')).valueAt(0, 0),
        const XlsxTextValue('secret'),
      );
    });
  });
  group('a workbook saved by desktop Excel', () {
    final bytes = excelDesktopWorkbook;

    test('lists its sheets, the hidden one marked', () {
      final result = listXlsxSheets(bytes);
      final sheets = (result as XlsxReadSuccess<List<XlsxSheetInfo>>).value;
      expect(sheets.map((s) => s.name), <String>['Data', 'Hidden']);
      expect(sheets.map((s) => s.isHidden), <bool>[false, true]);
    });

    test('reads every value; two lines keep one LF, not CR LF', () {
      final sheet = _sheet(decodeXlsxSheet(bytes));
      expect(sheet.rows, <List<XlsxValue?>>[
        const <XlsxValue?>[
          XlsxTextValue('Name'),
          XlsxTextValue('Amount'),
          XlsxTextValue('Date'),
        ],
        <XlsxValue?>[
          const XlsxTextValue('مرحبا بالعالم'),
          const XlsxNumberValue('1250.75', ''),
          XlsxDateValue(DateTime.utc(2025, 12, 9)),
        ],
        <XlsxValue?>[
          const XlsxTextValue('emoji 😀'),
          const XlsxNumberValue('0.3', ''),
          XlsxDateTimeValue(DateTime.utc(2025, 12, 9, 12)),
        ],
        const <XlsxValue?>[
          XlsxBoolValue(true),
          XlsxErrorValue('#DIV/0!'),
          XlsxNumberValue('0.75', ''),
        ],
        const <XlsxValue?>[
          XlsxNumberValue('-0.0015', ''),
          XlsxNumberValue('0.25', ''),
          XlsxTextValue('مرحبا بالعالم!'),
        ],
        const <XlsxValue?>[
          XlsxNumberValue('123456789012346000', ''),
          XlsxNumberValue('1251.05', ''),
          XlsxTextValue('Line one\nline two'),
        ],
        const <XlsxValue?>[],
        const <XlsxValue?>[XlsxTextValue('Merged title')],
      ]);
      expect(
        _sheet(decodeXlsxSheet(bytes, name: 'Hidden')).valueAt(0, 0),
        const XlsxTextValue('secret'),
      );
    });

    test('reads the merge, the note and the styles', () {
      final result = readXlsxSheetDetails(bytes);
      final details = (result as XlsxReadSuccess<XlsxSheetDetails>).value;
      expect(details.merges.map((m) => m.reference), <String>['A8:C8']);
      expect(details.comments, hasLength(1));
      expect(details.comments.single.cell, 'B2');
      expect(details.comments.single.text, 'Check this amount');
      final header = details.styleAt(0, 0);
      expect(header?.font?.bold, isTrue);
      expect(header?.fill?.rgb, 0x1B1F5E);
      expect(details.styleAt(1, 2)?.format?.code, r'yyyy\-mm\-dd');
      expect(details.styleAt(3, 2)?.format?.code, 'h:mm');
      expect(details.styleAt(4, 1)?.format?.code, '0%');
      expect(details.styleAt(5, 2)?.align?.wrap, isTrue);
    });
  });
}
