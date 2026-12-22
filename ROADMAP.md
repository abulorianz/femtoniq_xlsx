# femtoniq_xlsx — Roadmap

> `[x]` done with evidence, `[ ]` open. A release is published once all its
> items are done.

## 1.1.0 — reading, and the new name (published 2026-12-21)

- [x] Renamed from `femtoniq_xlsx_writer` (owner's decision, 2026-12-21).
  - [x] Package name, library file, imports, README and CHANGELOG.
  - [x] The owner renamed the GitHub repository to `femtoniq_xlsx`.
  - [x] The owner published `femtoniq_xlsx` 1.1.0 (merge
        `0931cf684676d6a5381666cefde3877d0cd66aee`) under the `femtoniq.com`
        publisher.
  - [x] `femtoniq_xlsx_writer` is discontinued, replaced by
        `femtoniq_xlsx` (checked on the pub.dev API, 2026-12-21).
  - [ ] The screenshot is taken again from `tool/showcase.dart`, whose
        caption now names `femtoniq_xlsx`.
- [x] Reading: `listXlsxSheets` and `decodeXlsxSheet`, with text, exact
      decimal numbers, dates (1900 and 1904), booleans and errors.
- [x] A sealed result with fixed error codes (decision 3 A).
- [x] General scope: any sheet by index or name; no title row assumed
      (decision 4).
- [x] Limits: Excel's own by default, plus a 200:1 compression ratio guard
      (decision 5 A); file, unpacked, row and column limits are options.
- [x] Own XML reader, designed after the event reader of `xml` (MIT), with
      no dependency on it (decision 2 A).
- [x] From `excel` (MIT), approved ideas only: sheets found through the
      workbook relationships, and dates told by their number format
      (decision 6). Not taken: whole-document parsing, unlimited unpacking.
- [ ] Read files made by Excel, LibreOffice and Google Sheets themselves.
      `NOT VERIFIED`; a fix goes out as 1.1.1.

## 1.2.0 — reading large sheets

- [x] Reading row by row: `readXlsxRows`, an `Iterable` of `XlsxRowRead`
      and a last `XlsxRowsFailed` (owner's choice, option 1, 2026-12-22).
- [x] The sheet is unpacked a piece at a time with the lazy inflate of
      `archive`, already a dependency; only the last 32 KiB are kept.
- [x] `decodeXlsxSheet` reads through the same reader.
- [x] Measured on 300,000 rows of 4 columns (7.9 MB file, 89 MB of sheet
      XML), compiled with `dart compile exe`: peak memory 213 MB before,
      42 MB with `readXlsxRows`, 143 MB with `decodeXlsxSheet`.

- [x] Reading merges, notes and cell styles: `readXlsxSheetDetails`, in the
      writer's types (owner's choice, option 1, 2026-12-22). Not read: row
      and column styles, theme and indexed colors, more than one border
      color.

## 2.0.0 — planned, not started

- [ ] A cell type with the value and its style together, a breaking change
      (owner's choice, option 3). Its plan goes to the owner before any
      code: what breaks, how users move, and whether `readXlsxSheetDetails`
      stays.

## Later, when a user needs it

- Faster unpacking with `dart:io` where it is available.
