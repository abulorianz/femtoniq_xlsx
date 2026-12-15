# femtoniq_xlsx_writer

Create Excel (.xlsx) files in pure Dart and Flutter. Lightweight, with exact
decimal numbers and support for any language.

![A workbook made with this package, open in Excel](https://raw.githubusercontent.com/abulorianz/femtoniq_xlsx_writer/main/screenshots/dashboard.png)

The picture is the output of [`tool/showcase.dart`](https://github.com/abulorianz/femtoniq_xlsx_writer/blob/main/tool/showcase.dart).

Created by [abu_lorianz](https://github.com/abulorianz) at
[FEMTONIQ](https://femtoniq.com).

It is a write-only Office Open XML (ECMA-376) writer. There is no native code,
and the only runtime dependency is `archive`.

## Use

```dart
import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';

const header = XlsxStyle(
  font: XlsxFont(bold: true, color: XlsxColor(0xFFFFFF)),
  fill: XlsxColor(0x1F4E78),
);

final bytes = encodeXlsx(<XlsxSheet>[
  XlsxSheet(
    name: 'Report',
    columnWidths: const <int>[30, 14],
    rowStyles: const <int, XlsxStyle>{0: header},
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
- Styles for a cell or a whole row: font, fill color, borders, alignment and
  text wrapping.
- Number formats: number, percent, text or your own Excel format code.
- Dates and date-times as real Excel dates.
- Column widths, given or estimated.
- Merged cells, frozen rows and columns, and filter buttons.
- Formulas.
- Print setup: paper, orientation, margins, fit to width and repeated rows.
- Data validation and conditional formatting.
- Links, comments and sheet protection.
- Pictures and charts.
- Row by row writing for large files.
- The same input gives the same bytes.

It throws `ArgumentError` for an empty workbook, an invalid or reserved sheet
name, too many rows or columns, a column width outside 0 to 255, or a cell over
32767 characters. Text is never cut.
Characters that XML cannot hold, such as most control characters, are removed.

## Styles

```dart
const money = XlsxStyle(format: XlsxFormat.custom('#,##0 "IQD"'));
XlsxNumber('125000', style: money);
```

The style of a cell replaces the style of its row; they are not merged. A row
style applies only to cells that are not `null`. Without a format, a number
keeps its own decimals. A format changes what is shown, not the stored value,
except `XlsxFormat.text`, which stores the number as text.

## Dates

```dart
XlsxDate(DateTime(2026, 12, 14));              // 2026-12-14
XlsxDateTime(DateTime(2026, 12, 14, 20, 30));  // 2026-12-14 20:30
XlsxDate(
  DateTime(2026, 12, 14),
  style: const XlsxStyle(format: XlsxFormat.custom('dd/mm/yyyy')),
);
```

`XlsxDate` uses the year, month and day. `XlsxDateTime` keeps the clock time as
given, with no time zone conversion. A day before 1900-03-01 or after
9999-12-31 is written as ISO text, because Excel cannot hold it correctly.

Give date columns a width, such as 12 for a date and 18 for a date-time. Excel
shows `####` in a column that is too narrow.

## Layout and printing

```dart
XlsxSheet(
  name: 'Report',
  merges: const [XlsxRange('A1:C1')],
  freezeRows: 2,
  filter: const XlsxRange('A2:C10'),
  autoWidth: true,
  printSetup: const XlsxPrintSetup(
    paper: XlsxPaper.a4,
    landscape: true,
    fitToWidth: true,
    repeatRows: 2,
  ),
  rows: rows,
);
```

Only the first cell of a merge holds a value, and its style covers the range.
Overlapping merges, a value in a covered cell and a merge over 1000000 cells
are refused.

`autoWidth` counts characters, so it is close but not exact. It skips formulas
and text merged across columns. A width in `columnWidths` wins for its column.

## Formulas

```dart
const XlsxFormula('SUM(B3:B10)');
```

Write the formula without `=`, with English function names and `,` between
arguments. The file holds no result: the application that opens it calculates,
and some viewers show the cell empty. Never build a formula from text you do not
trust; use `XlsxText`, which is never a formula.

## Rules, links and comments

```dart
XlsxSheet(
  name: 'Invoices',
  rows: rows,
  validations: const [
    XlsxValidation.list(XlsxRange('C2:C100'), ['Paid', 'Due']),
    XlsxValidation.number(XlsxRange('B2:B100'), min: '0', max: '1000000'),
  ],
  conditionalFormats: const [
    XlsxConditionalFormat.greaterThan(
      XlsxRange('B2:B100'),
      '100000',
      fill: XlsxColor(0xFFC7CE),
    ),
  ],
  links: const [XlsxHyperlink('A1', 'https://example.com')],
  comments: const [XlsxComment('B1', 'Amounts in IQD')],
  protection: const XlsxProtection(password: '1234'),
);
```

- A validation is checked by Excel while typing; values already written are not
  checked. Ranges cannot overlap. A list is at most 255 characters and its
  values hold no comma. `XlsxValidation.date` takes `from` and `to`.
- A conditional format can also use `lessThan`, `between`, `equalTo` or
  `containsText`, and `textColor`. Where two match, the first one wins.
- A link takes an `http`, `https` or `mailto` address. It does not change how
  the cell looks.
- On a protected sheet, cells styled `XlsxStyle(locked: false)` stay editable.

**Sheet protection is not security.** The file is not encrypted, the password is
kept as a weak 16-bit hash, and anyone can remove it. It only guards against
changes made by mistake.

`addSheet` of `XlsxStreamWriter` takes the same parameters.

## Pictures and charts

```dart
XlsxSheet(
  name: 'Report',
  rows: rows,
  images: [
    XlsxImage(cell: 'F1', bytes: logoBytes, width: 120, height: 60),
  ],
  charts: const [
    XlsxChart.column(
      cell: 'F6',
      title: 'Sales',
      categories: XlsxRange('A3:A4'),
      series: [XlsxSeries('Amount', XlsxRange('B3:B4'))],
    ),
  ],
);
```

- A picture is PNG or JPEG, placed on a cell and sized in pixels.
- A chart is `column`, `bar`, `line`, `area`, `pie` or `doughnut`, sized in
  pixels (480 by 280 by default). A pie or a doughnut takes one series.
- `dataLabels` writes the values, or percentages on a pie or a doughnut.
  `legend: false` hides the legend.
- Charts with axes take `categoryTitle` and `valueTitle`. `column`, `bar` and
  `area` can be `stacked`.
- `XlsxSeries('Amount', range, color: XlsxColor(0x2E75B6))` sets a color.
- `categories` and `values` are one row or one column of the same sheet, of the
  same length. The file holds no copy of the values, so a viewer that does not
  read the cells may show the chart empty.

`addSheet` of `XlsxStreamWriter` takes `images` and `charts` too, and keeps the
pictures in memory until `close`.

## Large files

`XlsxStreamWriter` writes row by row, so the rows are not held in memory:

```dart
import 'dart:io';

Future<void> export(Iterable<(String, int)> sales) async {
  final file = File('sales.xlsx').openWrite();
  final writer = XlsxStreamWriter(file);
  final sheet = writer.addSheet('Sales', freezeRows: 1);
  sheet.addRow(const [XlsxText('Name'), XlsxText('Total')]);
  var count = 0;
  for (final (name, total) in sales) {
    sheet.addRow([XlsxText(name), XlsxNumber('$total')]);
    if (++count % 1000 == 0) await file.flush();
  }
  await writer.close(); // Also closes the file.
}
```

The output is any `Sink<List<int>>`. Sheets are written one after the other, and
starting a sheet finishes the one before it. A finished row cannot be changed.

`addSheet` takes `columnWidths`, `rightToLeft`, `merges`, `freezeRows`,
`freezeColumns`, `filter`, `printSetup`, `validations`, `conditionalFormats`,
`links`, `comments` and `protection`. There is no `autoWidth`, because it
needs every row before the first one is written.

With `dart:io` (mobile, desktop and server) rows are compressed and passed on as
they are added. On the web each sheet is kept in memory until it is finished, and
the sink you give decides where the bytes go.

## Not supported

Reading files, calculating formulas, time-only values and durations.

`encodeXlsx` builds the workbook in memory. For large data, use
`XlsxStreamWriter`, or call `encodeXlsx` off the main isolate.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
