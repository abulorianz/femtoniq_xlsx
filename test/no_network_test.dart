@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

/// All that `lib/` may import, besides its own files. None of these opens a
/// connection, answers a request or keeps an HTTP response, so the package
/// has nothing that a shared web cache could be made to keep.
const Set<String> _allowed = <String>{
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:math',
  'dart:typed_data',
  'package:archive/archive.dart',
};

/// `dart:io` holds sockets and an HTTP server too, so only this name of it.
final RegExp _zlibOnly = RegExp(r'''^['"]dart:io['"]\s+show\s+ZLibCodec$''');

final RegExp _directive = RegExp(
  r'^(?:import|export)\s+([^;]+);',
  multiLine: true,
);
final RegExp _uri = RegExp(r'''['"]([^'"]+)['"]''');

/// What [source] imports or exports and may not.
List<String> _refused(String source) {
  final refused = <String>[];
  for (final directive in _directive.allMatches(source)) {
    final text = directive[1]!.trim();
    if (_zlibOnly.hasMatch(text)) continue;
    for (final match in _uri.allMatches(text)) {
      final uri = match[1]!;
      final isOwnFile =
          !uri.contains(':') || uri.startsWith('package:femtoniq_xlsx/');
      if (!isOwnFile && !_allowed.contains(uri)) refused.add(uri);
    }
  }
  return refused;
}

void main() {
  test('lib/ imports nothing that reaches a network', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final file in files) {
      expect(_refused(file.readAsStringSync()), isEmpty, reason: file.path);
    }
  });

  test('the check refuses an import that could', () {
    const sources = <String>[
      "import 'dart:io';",
      "import 'dart:io' show HttpServer;",
      "import 'dart:io' show ZLibCodec, HttpClient;",
      'import "dart:js_interop";',
      "import 'package:http/http.dart' as http;",
      "export 'package:shelf/shelf.dart';",
      "import 'a.dart'\n    if (dart.library.io) 'package:http/http.dart';",
    ];
    for (final source in sources) {
      expect(_refused(source), hasLength(1), reason: source);
    }
  });

  test('the check lets through what the package uses', () {
    const sources = <String>[
      "import 'dart:io' show ZLibCodec;",
      "import 'dart:typed_data' show Uint8List;",
      "import 'package:archive/archive.dart' show Deflate;",
      "import 'package:femtoniq_xlsx/femtoniq_xlsx.dart';",
      "import 'a.dart'\n    if (dart.library.io) 'b.dart';",
    ];
    for (final source in sources) {
      expect(_refused(source), isEmpty, reason: source);
    }
  });
}
