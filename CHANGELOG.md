## Unreleased

- Fix: a line break that desktop Excel saved as CR LF inside a cell's text
  read as CR LF; it now reads as LF, as XML 1.0 asks (a lone CR too). In an
  attribute, a tab or line break reads as a space. `&#13;` and Excel's
  `_x000D_` still give CR.
- Tests read a workbook saved by desktop Excel.
- Reading is about a third faster, with the same results: numbers and cell
  references are read by hand instead of with regular expressions, and the
  sheet's pieces are loaded with tighter loops. 300,000 rows took 2.8 s
  instead of 4.2 s with `readXlsxRows` (median of three runs).
- `decodeXlsxCells` gives each cell of a sheet its value and its style
  together, as `XlsxReadCell`, in one pass. A cell with a style and no
  value is kept. The existing functions do not change.
- `readXlsxSheetDetails` reads the merged cells, the notes and the style of
  each cell of a sheet, as `XlsxRange`, `XlsxComment` and `XlsxStyle`.
  Theme colors read as `null`.
- `readXlsxRows` reads a sheet one row at a time, as `XlsxRowRead` items and
  a last `XlsxRowsFailed` when the file cannot be read to its end. The sheet
  is unpacked a piece at a time, keeping only the last 32 KiB that deflate
  refers back to. Reading 300,000 rows took a peak of 42 MB instead of
  213 MB.
- `decodeXlsxSheet` uses the same reader, so it no longer holds the sheet's
  XML whole: the same file took 143 MB.
- Fix: a formula error that Google Sheets saves as text, such as
  `#DIV/0!`, reads as `XlsxErrorValue`, as it does from Excel. Only a
  formula cell whose text is exactly one of Excel's error codes is read so.
- Tests read a workbook made in Google Sheets.
- README: Excel's Protected View shows formula cells empty until editing is
  enabled, because the file holds no results.
- A new screenshot from desktop Excel, with the `femtoniq_xlsx` caption.
- A test reads a workbook saved by LibreOffice Calc itself.

## 1.1.0

The package is renamed from `femtoniq_xlsx_writer`, because it now reads too.
Change the dependency and the import to `femtoniq_xlsx`; the writing API is
unchanged.

- Reading: `listXlsxSheets` and `decodeXlsxSheet` read the sheets of a
  workbook as text, exact decimal numbers, dates, booleans and errors.
- A read gives `XlsxReadSuccess` or `XlsxReadFailure` with a fixed
  `XlsxReadError` code. A damaged or hostile file never throws.
- `XlsxReadLimits`: Excel's own limits by default, a guard against zip
  bombs, and optional limits on file and unpacked size, rows and columns.
- Reads the 1900 and 1904 date systems, shared, inline and rich text, files
  with or without cell references, and XML with namespace prefixes.

## 1.0.1

- A screenshot in the README and on pub.dev, and the script that makes its
  workbook. No code changes.

## 1.0.0

The API is stable from this version.

- Breaking: `XlsxSheet.boldRows` is removed. Use `rowStyles`.
- `archive` 4.5.1 or later is needed. Older versions fail on Node with Dart 3.8.

## 0.7.0

- Pictures: PNG and JPEG.
- Charts: column, bar, line, area, pie and doughnut, with data labels, axis
  titles, series colors and stacking.

## 0.6.0

- Data validation: drop-down lists and bounds for numbers and dates.
- Conditional formatting: fill and text color by value.
- Links (`http`, `https`, `mailto`) and comments.
- Sheet protection, and `XlsxStyle.locked` for cells that stay editable.

## 0.5.0

- Streaming: `XlsxStreamWriter` writes a workbook row by row for large data.

## 0.4.0

- Merged cells, frozen rows and columns, and filter buttons.
- Automatic column widths.
- Formulas: `XlsxFormula`.
- Print setup: paper, orientation, margins, fit to width and repeated rows.

## 0.3.0

- Date and date-time cells: `XlsxDate` and `XlsxDateTime`.

## 0.2.0

- Styles for cells and rows: font, fill, borders, alignment and wrapping.
- Number formats: number, percent, text and custom codes.
- Deprecated `XlsxSheet.boldRows`; use `rowStyles`.

## 0.1.0

- First version: write-only workbooks with text, exact decimal numbers, bold
  rows, column widths and right-to-left sheets.
- Refuses column widths outside 0 to 255 and the reserved sheet name `History`.
  Numbers with more than 30 decimals are written as text.
