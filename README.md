# femtoniq_xlsx

Read and write Excel (.xlsx) files in pure Dart and Flutter. Exact decimal
numbers, any language, and safe limits for files you did not make.

This package was `femtoniq_xlsx_writer` up to 1.0.1. The writing API is the
same; change the dependency and the import to `femtoniq_xlsx`.

![A workbook made with this package, open in Excel](https://raw.githubusercontent.com/abulorianz/femtoniq_xlsx/main/screenshots/dashboard.png)

The picture is the output of [`tool/showcase.dart`](https://github.com/abulorianz/femtoniq_xlsx/blob/main/tool/showcase.dart).

Created by [abu_lorianz](https://github.com/abulorianz) at
[FEMTONIQ](https://femtoniq.com).

It reads and writes Office Open XML (ECMA-376) workbooks. There is no native
code, and the only runtime dependency is `archive`.

## Use

```dart
import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';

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

## Read

```dart
import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';

final result = decodeXlsxSheet(
  bytes, // or name: 'Subscribers', or index: 1
  limits: const XlsxReadLimits(
    maxFileBytes: 32 * 1024 * 1024,
    maxUnpackedBytes: 256 * 1024 * 1024,
  ),
);
switch (result) {
  case XlsxReadSuccess(:final value):
    for (final row in value.rows) {
      // Each cell is null when empty, or one of the XlsxValue types.
    }
  case XlsxReadFailure(:final error):
    // A fixed code, such as XlsxReadError.damaged. Show your own message.
}
```

`listXlsxSheets(bytes)` gives the name of each sheet, in the order of its
tabs, and whether it is hidden or holds no cells, such as a chart sheet.

A cell reads as one of:

- `XlsxTextValue`, from shared, inline or formula text, rich text joined.
  A line break reads as `\n`, also where Excel saved `\r\n`.
- `XlsxNumberValue`, as plain decimal text such as `0.0015`, never a
  `double`. Excel keeps numbers as doubles and shows 15 significant digits;
  the value is rounded the same way, so `0.30000000000000004` reads as `0.3`.
  `raw` holds the text as stored.
- `XlsxDateValue` and `XlsxDateTimeValue`, for a number with a date or time
  format, in both the 1900 and the 1904 date systems. The `DateTime` is UTC
  only so its fields are the clock time of the file; do not convert it.
  Durations such as `[h]:mm`, and numbers outside Excel's dates, stay numbers.
- `XlsxBoolValue` and `XlsxErrorValue` (`#DIV/0!`, `#N/A`…). Google Sheets
  saves a formula's error as text; a formula cell whose text is exactly one
  of Excel's error codes reads as `XlsxErrorValue` too.

A formula gives the result saved with the file. A file that no spreadsheet
program has opened may hold none, and the cell reads as empty. Rows start at
row 1 and run to the last filled row; each row runs to its last filled cell.
Which row holds the titles is the caller's choice.

### Row by row

`readXlsxRows` reads one row at a time, for sheets too large to hold whole.
The sheet is unpacked a piece at a time, so neither its rows nor its XML are
all in memory; the shared text of the workbook is.

```dart
for (final item in readXlsxRows(bytes, name: 'Subscribers')) {
  switch (item) {
    case XlsxRowRead(:final row):
      // row.index counts from 0; row.cells runs to the last filled cell.
    case XlsxRowsFailed(:final error):
      // Comes last, when the file cannot be read to its end.
  }
}
```

Rows with no value are left out, so read the position from `row.index`.
Rows come in the order of the file. The rows before a failure were read from
the file, but the failure can be about the file as a whole, such as a
checksum at the end of the sheet. Each pass over the result reads the file
again. A wrong argument throws when `readXlsxRows` is called, before any
reading. `decodeXlsxSheet` uses the same reader.

### Merges, notes and styles

`readXlsxSheetDetails` reads the merged cells, the notes and the style of
each cell of a sheet, in the types the writer takes, so a sheet that is read
can be written again in the same shape:

```dart
switch (readXlsxSheetDetails(bytes, name: 'Subscribers')) {
  case XlsxReadSuccess(:final value):
    value.merges;          // [XlsxRange('A1:F1')]
    value.comments;        // [XlsxComment('B2', 'Check this', author: 'Ali')]
    value.styleAt(0, 0);   // XlsxStyle(font: XlsxFont(bold: true), ...)
  case XlsxReadFailure(:final error):
    // The same codes as decodeXlsxSheet.
}
```

A cell with the default look has no style, and a cell can have a style and
no value. Only the styles of cells are read, not those of whole rows or
columns. Colors are read when the file gives them as RGB; theme and indexed
colors read as `null`. A border keeps one color, the first one given, and a
line the writer has no name for reads as the nearest it has. A threaded
comment of Excel 365 reads as the plain note Excel saves beside it. The
values are read with `decodeXlsxSheet` or `readXlsxRows`.

### Values and styles together

`decodeXlsxCells` gives each cell its value and its style, in one pass over
the sheet. A cell with a style and no value, such as a filled empty cell, is
kept:

```dart
switch (decodeXlsxCells(bytes, name: 'Subscribers')) {
  case XlsxReadSuccess(:final value):
    final cell = value.cellAt(0, 0); // XlsxReadCell, or null
    cell?.value;                     // an XlsxValue, or null
    cell?.style;                     // an XlsxStyle, or null for the default
  case XlsxReadFailure(:final error):
    // The same codes as decodeXlsxSheet.
}
```

The styles have the limits written above. `decodeXlsxSheet` and
`readXlsxSheetDetails` do not change.

### Limits and failures

A damaged or hostile file never throws. It gives an `XlsxReadFailure` with
one of these codes: `notXlsx`, `legacyOrEncrypted` (an old `.xls`, or a file
with a password), `damaged`, `unsupported` (ZIP64, a compression other than
deflate, XML that is not UTF-8, a chart sheet), `tooLarge`, `tooManyRows`,
`tooManyColumns` and `sheetNotFound`. Only a wrong argument throws an
`ArgumentError`.

By default the limits are Excel's own, 1,048,576 rows and 16,384 columns,
and every part may unpack to at most 200 times its packed size, which stops a
zip bomb before it fills the memory. Set `maxFileBytes`, `maxUnpackedBytes`,
`maxRows` and `maxColumns` lower for files you did not make.

Only the parts of the sheet that is read are unpacked: the workbook, its
styles, its shared text and that sheet. Checksums and sizes are checked. The
XML reader refuses a document type declaration, so no entity can expand.

### Off the main isolate

The functions are synchronous and keep no state, so a large file can be read
without freezing the screen:

```dart
final result = await Isolate.run(() => decodeXlsxSheet(bytes));
```

On the web there are no isolates; the call runs where it is made.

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
and some viewers show the cell empty. Excel opens a downloaded or emailed file in
Protected View, which does not calculate, so formula cells and charts built on
them stay empty until the user clicks **Enable Editing**. Never build a formula
from text you do not trust; use `XlsxText`, which is never a formula.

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

Calculating formulas, writing time-only values and durations, and reading
pictures, charts, row and column styles, or theme colors.

`encodeXlsx` builds the workbook in memory. For large data, use
`XlsxStreamWriter`, or call `encodeXlsx` off the main isolate.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
