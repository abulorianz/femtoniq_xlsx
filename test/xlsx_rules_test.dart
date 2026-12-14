import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:femtoniq_xlsx_writer/src/xlsx_protection_xml.dart';
import 'package:test/test.dart';

import 'helpers.dart';

XlsxSheet _sheet({
  List<XlsxValidation> validations = const <XlsxValidation>[],
  List<XlsxConditionalFormat> formats = const <XlsxConditionalFormat>[],
}) => XlsxSheet(
  name: 'S',
  rows: const <List<XlsxCell?>>[],
  validations: validations,
  conditionalFormats: formats,
);

void main() {
  const column = XlsxRange('B2:B9');
  const red = XlsxColor(0xFF0000);

  test('writes list, number and date validations', () {
    final xml = worksheetOf(
      _sheet(
        validations: <XlsxValidation>[
          const XlsxValidation.list(XlsxRange('A2:A9'), ['Paid', 'a "b" <c>']),
          const XlsxValidation.number(column, min: '0', max: '10.5'),
          XlsxValidation.date(
            const XlsxRange('C2:C9'),
            from: DateTime(2026, 1, 1),
          ),
        ],
      ),
    );
    expect(xml, contains('<dataValidations count="3">'));
    expect(
      xml,
      contains(
        '<formula1>&quot;Paid,a &quot;&quot;b&quot;&quot; &lt;c&gt;&quot;'
        '</formula1>',
      ),
    );
    expect(xml, contains('type="decimal" operator="between"'));
    expect(xml, contains('<formula2>10.5</formula2>'));
    expect(xml, contains('type="date" operator="greaterThanOrEqual"'));
    expect(xml, contains('<formula1>46023</formula1>'));
  });

  test('refuses validations Excel would not take', () {
    final bad = <List<XlsxValidation>>[
      const [XlsxValidation.list(column, <String>[])],
      const [
        XlsxValidation.list(column, ['a,b']),
      ],
      [
        XlsxValidation.list(column, ['x' * 256]),
      ],
      const [XlsxValidation.number(column)],
      const [XlsxValidation.number(column, min: '2', max: '1')],
      const [XlsxValidation.number(column, min: '1e3')],
      [XlsxValidation.date(column, to: DateTime(1800))],
      const [
        XlsxValidation.number(column, min: '1'),
        XlsxValidation.number(XlsxRange('A9:C9'), min: '1'),
      ],
    ];
    for (final validations in bad) {
      expect(
        () => encodeXlsx([_sheet(validations: validations)]),
        throwsArgumentError,
      );
    }
  });

  test('writes conditional formats and their colors', () {
    final parts = partsOf([
      _sheet(
        formats: const [
          XlsxConditionalFormat.greaterThan(column, '100', fill: red),
          XlsxConditionalFormat.between(column, '1', '5', textColor: red),
          XlsxConditionalFormat.equalTo(column, '0', fill: red),
          XlsxConditionalFormat.containsText(column, 'du"e', fill: red),
        ],
      ),
    ]);
    final xml = parts['xl/worksheets/sheet1.xml']!;
    expect(xml, contains('priority="1" type="cellIs" operator="greaterThan"'));
    expect(xml, contains('<formula>1</formula><formula>5</formula>'));
    expect(xml, contains('operator="equal">'));
    expect(xml, contains('SEARCH(&quot;du&quot;&quot;e&quot;,B2)'));
    // The same colors are declared once.
    expect(parts['xl/styles.xml'], contains('<dxfs count="2">'));
    expect(
      () => encodeXlsx([
        _sheet(formats: const [XlsxConditionalFormat.lessThan(column, '1')]),
      ]),
      throwsArgumentError,
    );
  });

  test('writes links with their relationships', () {
    final parts = partsOf(const [
      XlsxSheet(
        name: 'S',
        rows: <List<XlsxCell?>>[],
        links: [XlsxHyperlink('A1', 'https://example.com/?a=1&b=2')],
      ),
    ]);
    final xml = parts['xl/worksheets/sheet1.xml']!;
    expect(xml, contains('<hyperlink ref="A1" r:id="rIdLink1"/>'));
    expect(xml, contains('xmlns:r='));
    expect(
      parts['xl/worksheets/_rels/sheet1.xml.rels'],
      contains('Target="https://example.com/?a=1&amp;b=2"'),
    );
  });

  test('refuses other schemes and two links on a cell', () {
    for (final links in const [
      [XlsxHyperlink('A1', 'file:///etc/passwd')],
      [XlsxHyperlink('A1', 'javascript:alert(1)')],
      [XlsxHyperlink('A1:B2', 'https://a.b')],
      [XlsxHyperlink('A1', 'https://a.b'), XlsxHyperlink('A1', 'mailto:a@b.c')],
    ]) {
      expect(
        () => encodeXlsx([XlsxSheet(name: 'S', rows: const [], links: links)]),
        throwsArgumentError,
      );
    }
  });

  test('writes comments, with shape numbers of their own per sheet', () {
    const comments = [XlsxComment('B3', 'a < b', author: 'Ali')];
    final parts = partsOf(const [
      XlsxSheet(name: 'A', rows: [], comments: comments),
      XlsxSheet(name: 'B', rows: []),
      XlsxSheet(name: 'C', rows: [], comments: comments),
    ]);
    expect(parts['xl/comments1.xml'], contains('<author>Ali</author>'));
    expect(parts['xl/comments1.xml'], contains('a &lt; b'));
    expect(parts['xl/drawings/vmlDrawing1.vml'], contains('_x0000_s1025'));
    expect(parts['xl/drawings/vmlDrawing3.vml'], contains('_x0000_s2049'));
    expect(
      parts['xl/drawings/vmlDrawing1.vml'],
      contains('<x:Row>2</x:Row><x:Column>1</x:Column>'),
    );
    expect(parts['[Content_Types].xml'], contains('/xl/comments3.xml'));
    expect(parts.keys, isNot(contains('xl/comments2.xml')));
    expect(parts['xl/worksheets/sheet1.xml'], contains('<legacyDrawing '));
  });

  test('protects a sheet and leaves unlocked cells open', () {
    final parts = partsOf(const [
      XlsxSheet(
        name: 'S',
        rows: [
          [XlsxText('a', style: XlsxStyle(locked: false))],
        ],
        protection: XlsxProtection(password: 'test'),
      ),
    ]);
    expect(
      parts['xl/worksheets/sheet1.xml'],
      contains('<sheetProtection password="CBEB" sheet="1"'),
    );
    expect(parts['xl/styles.xml'], contains('<protection locked="0"/>'));
    expect(passwordHash('password'), '83AF');
  });

  test('refuses a password it cannot hash, without repeating it', () {
    for (final password in ['', 'x' * 16, 'سر']) {
      expect(
        () => encodeXlsx([
          XlsxSheet(
            name: 'S',
            rows: const [],
            protection: XlsxProtection(password: password),
          ),
        ]),
        throwsA(
          isA<ArgumentError>().having(
            (e) => password.isEmpty || !e.toString().contains(password),
            'hides the password',
            isTrue,
          ),
        ),
      );
    }
  });
}
