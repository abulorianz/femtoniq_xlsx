# femtoniq_xlsx — Roadmap

> `[x]` done with evidence, `[ ]` open. A release is published once all its
> items are done.

## 1.1.0 — reading, and the new name

- [ ] Renamed from `femtoniq_xlsx_writer` (owner's decision, 2026-12-21).
  - [x] Package name, library file, imports, README and CHANGELOG.
  - [ ] The owner renames the GitHub repository to `femtoniq_xlsx`.
  - [ ] The owner publishes `femtoniq_xlsx` 1.1.0 and transfers it to the
        `femtoniq.com` publisher.
  - [ ] The owner marks `femtoniq_xlsx_writer` discontinued, replaced by
        `femtoniq_xlsx`.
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
- [ ] Opened in Excel, LibreOffice and Google Sheets files made by the owner.

## Later, when a user needs it

- Reading row by row (`Iterable`) for very large sheets.
- Faster unpacking with `dart:io` where it is available.
- Reading merges, styles and comments.
