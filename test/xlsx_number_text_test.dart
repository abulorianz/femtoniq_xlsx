import 'dart:math';

import 'package:femtoniq_xlsx/src/read/xlsx_number_text.dart';
import 'package:test/test.dart';

import 'reference/plain_decimal_reference.dart';

void main() {
  test('the hand-written number reader agrees with the reference', () {
    final random = Random(20261222);
    const pieces = <String>[
      '',
      '0',
      '00',
      '1',
      '5',
      '9',
      '12',
      '999999999999999',
      '9999999999999999',
      '123456789012345678',
      '0001',
      '.',
      '-',
      '+',
      'e',
      'E',
      'e+',
      'E-',
      '5',
      ' ',
      'x',
      '1e',
      '12345',
      '50000',
      '4999',
      '٣',
    ];
    final cases = <String>[
      '0',
      '-0',
      '1',
      '-1.5',
      '0.30000000000000004',
      '1.5E-3',
      '1e308',
      '123456789012345678',
      '0.1234567890123456789',
      '9.999999999999999E2',
      '99999999999999995',
      '.5',
      '5.',
      '+7',
      ' 42 ',
      '1e10000',
      '1e1000',
      '',
      ' ',
      '-',
      '+',
      '.',
      'e5',
      '1e',
      '1.2.3',
      '١٢',
      'NaN',
      'Infinity',
      '0000.0000',
      '-0.000',
      '1E+0004',
      '1e-0',
    ];
    for (var i = 0; i < 50000; i++) {
      final buffer = StringBuffer();
      final parts = 1 + random.nextInt(5);
      for (var p = 0; p < parts; p++) {
        buffer.write(pieces[random.nextInt(pieces.length)]);
      }
      cases.add(buffer.toString());
    }
    for (var i = 0; i < 50000; i++) {
      final sign = random.nextBool() ? '-' : '';
      final whole = random.nextInt(1 << 31) * random.nextInt(1 << 20);
      final fraction = random.nextInt(1000000).toString().padLeft(6, '0');
      final exponent = random.nextBool()
          ? 'E${random.nextBool() ? '-' : '+'}${random.nextInt(30)}'
          : '';
      cases.add('$sign$whole.$fraction$exponent');
      cases.add('${random.nextDouble() * pow(10, random.nextInt(40) - 20)}');
    }
    for (final text in cases) {
      expect(plainDecimal(text), referencePlainDecimal(text), reason: text);
    }
  });
}
