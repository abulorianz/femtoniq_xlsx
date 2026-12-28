# femtoniq_xlsx — Agent Entry Point

> Approved by the owner on 2026-12-21. A new permanent rule here needs the
> owner's explicit approval.

Read this file, then [`ROADMAP.md`](ROADMAP.md), before any change.

## Boundary

- A general, public package on pub.dev. It holds no code, names, rules or
  limits from any app that uses it, Mowalled OS included. An app's needs
  become general options here, never special cases.
- Inspiration from another package or project is shown to the owner first
  (what is taken, what is not, and its license), and used only once he
  approves. No code is copied.

## What the package keeps

- Pure Dart: no native code, and it runs on the web (CI tests on Node,
  without `dart:io`).
- No network: it opens no connection, answers no request and keeps no HTTP
  response, so it gives web cache poisoning nothing to work on. A change that
  needs one is the owner's decision first. `test/no_network_test.dart` checks
  every import in `lib/`.
- `archive` is the only runtime dependency. A new one needs the owner's
  approval.
- Writing refuses what Excel cannot hold, and never cuts it silently.
- Reading never throws for a damaged or hostile file: it gives an
  `XlsxReadFailure` with a fixed `XlsxReadError` code. Only wrong arguments
  throw.
- Reading stays within `XlsxReadLimits`, and the default limits are Excel's
  own plus the zip-bomb guard.
- No accounts: it signs nobody in, sends no email and keeps no session, so
  there is no account to take before its owner comes. A sheet or workbook
  password is Excel's edit lock and never a sign-in; the file holds only its
  hash. A change that needs an account is the owner's decision first.
- Numbers pass as exact decimal text, never through a `double`.
- The same input gives the same bytes.

## Work

- `main` is protected: a branch, a pull request and a passing CI, then the
  owner merges. Give the full commit SHA after any change.
- Features are gathered and published together in one release; the owner
  publishes.
- Before a pull request: `dart format`, `dart analyze --fatal-infos`,
  `dart test`, `dart test -p node`, and the same with
  `dart pub downgrade archive`. A check that did not run is reported as
  `NOT VERIFIED`.
- Every change of behaviour has tests, and the CHANGELOG and README say it.
