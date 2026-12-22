import 'dart:math';

import 'package:femtoniq_xlsx/src/read/xlsx_cell_reference.dart';
import 'package:test/test.dart';

/// The reading of 1.1.0, kept as the reference.
final RegExp _reference = RegExp(r'^([A-Z]{1,3})([0-9]{1,7})$');

(int, int)? _byRegExp(String text) {
  final match = _reference.firstMatch(text);
  if (match == null) return null;
  final column =
      match
          .group(1)!
          .codeUnits
          .fold(0, (index, unit) => index * 26 + unit - 0x40) -
      1;
  return (column, int.parse(match.group(2)!) - 1);
}

void main() {
  test('the hand-written cell reader agrees with the reference', () {
    final random = Random(1222);
    const alphabet = 'AZBMXaz0123456789 \$:-';
    final cases = <String>[
      'A1',
      'B12',
      'XFD1048576',
      'AA10',
      'ZZZ9999999',
      'A0',
      'A',
      '1',
      '',
      'a1',
      'AAAA1',
      'A12345678',
      'A1 ',
      ' A1',
      '\$A\$1',
      'A-1',
      'Ä1',
    ];
    for (var i = 0; i < 100000; i++) {
      final length = random.nextInt(11);
      cases.add(
        String.fromCharCodes([
          for (var j = 0; j < length; j++)
            alphabet.codeUnitAt(random.nextInt(alphabet.length)),
        ]),
      );
      final letters = 1 + random.nextInt(3);
      cases.add(
        '${String.fromCharCodes([for (var j = 0; j < letters; j++) 0x41 + random.nextInt(26)])}'
        '${random.nextInt(9999999)}',
      );
    }
    for (final text in cases) {
      expect(readCellReference(text), _byRegExp(text), reason: text);
    }
  });
}
