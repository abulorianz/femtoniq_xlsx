# femtoniq_xlsx_writer

Create Excel (.xlsx) files in pure Dart and Flutter. Lightweight, with exact
decimal numbers and support for any language.

It is a write-only Office Open XML (ECMA-376) writer. There is no native code,
and the only runtime dependency is `archive`.

## Use

```dart
import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';

final bytes = encodeXlsx(<XlsxSheet>[
  XlsxSheet(
    name: 'Report',
    columnWidths: const <int>[30, 14],
    boldRows: const <int>{0},
    rows: <List<XlsxCell?>>[
      const <XlsxCell?>[XlsxText('Name'), XlsxText('Amount')],
      <XlsxCell?>[const XlsxText('Ali'), XlsxNumber('125000.250')],
    ],
  ),
]);
```

`bytes` is the whole file. Saving or sharing it is the caller's job, for
example `File('report.xlsx').writeAsBytesSync(bytes)` outside the web.

## Features

- Several sheets in one workbook.
- Text in any language, with right-to-left sheets (`rightToLeft: true`).
- Text is never a formula, so `=1+1` stays text.
- Numbers from plain decimal text, shown with thousands separators and their
  own decimals. Above 15 significant digits or 30 decimals the value is written
  as text, because Excel would change or hide digits.
- Bold rows and column widths.
- The same input gives the same bytes.

It throws `ArgumentError` for an empty workbook, an invalid or reserved sheet
name, too many rows or columns, a column width outside 0 to 255, or a cell over
32767 characters. Text is never cut.
Characters that XML cannot hold, such as most control characters, are removed.

## Not supported

Reading files, formulas, date cells, colors, merged cells and images.

The workbook is built in memory. For large data, call `encodeXlsx` off the main
isolate.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
