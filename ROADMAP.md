# femtoniq_xlsx — Roadmap

> `[x]` done with evidence, `[ ]` open. A release is published once all its
> items are done.

## 1.1.0 — reading, and the new name (published 2026-12-21)

- [x] Renamed from `femtoniq_xlsx_writer` (owner's decision, 2026-12-21).
  - [x] Package name, library file, imports, README and CHANGELOG.
  - [x] The owner renamed the GitHub repository to `femtoniq_xlsx`.
  - [x] The owner published `femtoniq_xlsx` 1.1.0 (merge
        `63b03bc2db71a9e08f68e7026094984dd21e0f83`) under the `femtoniq.com`
        publisher.
  - [x] `femtoniq_xlsx_writer` is discontinued, replaced by
        `femtoniq_xlsx` (checked on the pub.dev API, 2026-12-21).
  - [x] The screenshot is taken again from `tool/showcase.dart`, whose
        caption now names `femtoniq_xlsx` (the owner, in desktop Excel,
        2026-12-22).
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
- [x] The README says that Excel's Protected View shows formula cells empty
      until editing is enabled (owner's decision, option 1, 2026-12-22).

## 1.2.0 — real files, large sheets, details and speed (published 2026-12-22)

> One release for what was planned as 1.1.1, 1.2.0 and 1.3.0: it adds
> public API, so by semantic versioning it is a minor release.

- [x] The owner published `femtoniq_xlsx` 1.2.0 (merge
      `83b71e9383df38181c22c34e7a4399f2f9ba7620`, signed tag `v1.2.0`) under
      the `femtoniq.com` publisher.

- [x] Read files made by Excel, LibreOffice and Google Sheets themselves.
      The fixes go out in 1.2.0.
  - [x] LibreOffice Calc 24.2: a workbook it saved reads correctly, kept in
        `test/real_files/` and checked by `test/xlsx_real_files_test.dart`.
        It needed no fix. A time of day alone, such as `18:00`, reads as a
        number, as the README says; reading it as a time would be new API.
  - [x] Excel (desktop, AppVersion 16.0300): the check workbook, saved by
        the owner, kept in `test/real_files/` with the saving folder and
        name blanked. One fault fixed: CR LF inside cell text now reads as
        LF, as XML 1.0 asks (2026-12-22).
  - [x] Google Sheets: a workbook the owner downloaded from it, kept in
        `test/real_files/`. One fault fixed: Sheets saves a formula's error
        as text; a formula cell whose text is exactly one of Excel's error
        codes now reads as an error (owner's choice, option 1, 2026-12-22).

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

- [x] `decodeXlsxCells`: each cell with its value and its style, without
      breaking the API (owner's choice, option 1 of the 2.0.0 plan,
      2026-12-22). No 2.0.0 is planned.

- [x] Faster reading where the time goes (owner's choice, option 2 then
      option 1, 2026-12-22). Measured on 300,000 rows: unpacking was 5% of
      the time, so `dart:io` unpacking was left out. Numbers and cell
      references are read by hand, each checked against the 1.1.0 reader
      kept in `test/reference/`, and the piece loader uses tighter loops:
      `readXlsxRows` 4.2 s to 2.8 s, `decodeXlsxSheet` 4.4 s to 3.1 s
      (medians of three runs, compiled with `dart compile exe`).

## Later, when a user needs it

- Faster unpacking with `dart:io` where it is available: measured as 5% of
  reading time on 2026-12-22, so only if a user needs it.
