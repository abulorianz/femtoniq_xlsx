import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';
import 'package:femtoniq_xlsx_writer/src/stream/xlsx_deflate_buffered.dart'
    as buffered;
import 'package:test/test.dart';

import 'helpers.dart';

final class _Bytes implements Sink<List<int>> {
  final BytesBuilder data = BytesBuilder();
  var closed = false;

  @override
  void add(List<int> chunk) => data.add(chunk);

  @override
  void close() => closed = true;
}

Map<String, String> _read(_Bytes sink) => <String, String>{
  for (final file in ZipDecoder().decodeBytes(
    sink.data.toBytes(),
    verify: true,
  ))
    file.name: utf8.decode(file.content as List<int>),
};

void main() {
  test('writes the same parts as encodeXlsx', () async {
    const header = XlsxStyle(fill: XlsxColor(0x1F4E78));
    final rows = <List<XlsxCell?>>[
      <XlsxCell?>[const XlsxText('تقرير', style: header)],
      <XlsxCell?>[const XlsxText('a'), XlsxNumber('1250.50'), null],
      <XlsxCell?>[XlsxDate(DateTime(2026, 12, 14))],
      <XlsxCell?>[const XlsxFormula('SUM(B2:B2)')],
    ];
    final merges = <XlsxRange>[XlsxRange('A1:C1'), XlsxRange('D4:D6')];
    final expected = partsOf(<XlsxSheet>[
      XlsxSheet(
        name: 'One',
        rows: <List<XlsxCell?>>[
          ...rows.sublist(0, 3),
          <XlsxCell?>[...rows[3], null, null, const XlsxText('m')],
        ],
        rowStyles: const <int, XlsxStyle>{3: header},
        merges: merges,
        columnWidths: const <int>[12, 20],
        freezeRows: 1,
        rightToLeft: true,
        filter: XlsxRange('A2:C3'),
        printSetup: const XlsxPrintSetup(repeatRows: 1, fitToWidth: true),
      ),
      const XlsxSheet(name: 'Two', rows: <List<XlsxCell?>>[]),
    ]);

    final sink = _Bytes();
    final writer = XlsxStreamWriter(sink);
    final one = writer.addSheet(
      'One',
      merges: merges,
      columnWidths: const <int>[12, 20],
      freezeRows: 1,
      rightToLeft: true,
      filter: XlsxRange('A2:C3'),
      printSetup: const XlsxPrintSetup(repeatRows: 1, fitToWidth: true),
    );
    rows.sublist(0, 3).forEach(one.addRow);
    one.addRow(<XlsxCell?>[
      ...rows[3],
      null,
      null,
      const XlsxText('m'),
    ], style: header);
    writer.addSheet('Two');
    await writer.close();

    expect(_read(sink), expected);
    expect(sink.closed, isTrue);
  });

  test('writes the same rules, links and comments as encodeXlsx', () async {
    const range = XlsxRange('A2:A9');
    const validations = [XlsxValidation.number(range, min: '1')];
    const formats = [
      XlsxConditionalFormat.lessThan(range, '5', fill: XlsxColor(0xFF0000)),
    ];
    const links = [XlsxHyperlink('B1', 'https://example.com')];
    const comments = [XlsxComment('C1', 'note')];
    const protection = XlsxProtection(password: 'abc');
    final expected = partsOf(const [
      XlsxSheet(
        name: 'One',
        rows: [],
        validations: validations,
        conditionalFormats: formats,
        links: links,
        comments: comments,
        protection: protection,
      ),
    ]);

    final sink = _Bytes();
    final writer = XlsxStreamWriter(sink)
      ..addSheet(
        'One',
        validations: validations,
        conditionalFormats: formats,
        links: links,
        comments: comments,
        protection: protection,
      );
    await writer.close();

    expect(_read(sink), expected);
  });

  test('writes the same pictures and charts as encodeXlsx', () async {
    final images = [
      XlsxImage(
        cell: 'A1',
        bytes: Uint8List.fromList(const [0xFF, 0xD8, 0xFF]),
        width: 5,
        height: 5,
      ),
    ];
    const charts = [
      XlsxChart.line(
        cell: 'C1',
        categories: XlsxRange('A1:A2'),
        series: [XlsxSeries('s', XlsxRange('B1:B2'))],
      ),
    ];
    Map<String, List<int>> files(List<int> bytes) => {
      for (final file in ZipDecoder().decodeBytes(bytes, verify: true))
        file.name: file.content as List<int>,
    };
    final expected = files(
      encodeXlsx([
        XlsxSheet(name: 'One', rows: const [], images: images, charts: charts),
      ]),
    );

    final sink = _Bytes();
    final writer = XlsxStreamWriter(sink)
      ..addSheet('One', images: images, charts: charts);
    await writer.close();

    expect(files(sink.data.toBytes()), expected);
  });

  test('passes bytes on before the sheet is finished', () async {
    final sink = _Bytes();
    final writer = XlsxStreamWriter(sink);
    final sheet = writer.addSheet('One');
    final before = sink.data.length;
    for (var i = 0; i < 20000; i++) {
      sheet.addRow(<XlsxCell?>[XlsxText('row $i'), XlsxNumber('$i')]);
    }
    expect(sink.data.length, greaterThan(before + 10000));
    await writer.close();
    expect(_read(sink)['xl/worksheets/sheet1.xml'], contains('row 19999'));
  }, testOn: 'vm');

  test('leaves out a row it refused and goes on', () async {
    final sink = _Bytes();
    final writer = XlsxStreamWriter(sink);
    final sheet = writer.addSheet('One', merges: [XlsxRange('A1:B1')]);
    expect(
      () => sheet.addRow(const <XlsxCell?>[XlsxText('a'), XlsxText('b')]),
      throwsArgumentError,
    );
    expect(
      () => sheet.addRow(<XlsxCell?>[XlsxText('x' * 32768)]),
      throwsArgumentError,
    );
    sheet.addRow(const <XlsxCell?>[XlsxText('kept')]);
    await writer.close();
    final xml = _read(sink)['xl/worksheets/sheet1.xml']!;
    expect('<row '.allMatches(xml), hasLength(1));
    expect(xml, contains('kept'));
  });

  test('keeps no merge style from a refused row', () async {
    const filled = XlsxStyle(fill: XlsxColor(0xFF0000));
    final sink = _Bytes();
    final writer = XlsxStreamWriter(sink);
    final sheet = writer.addSheet('One', merges: [XlsxRange('A1:A3')]);
    expect(
      () => sheet.addRow(<XlsxCell?>[
        const XlsxText('a', style: filled),
        XlsxText('x' * 32768),
      ]),
      throwsArgumentError,
    );
    sheet
      ..addRow(const <XlsxCell?>[null])
      ..addRow(const <XlsxCell?>[null]);
    await writer.close();
    expect(_read(sink)['xl/worksheets/sheet1.xml'], isNot(contains('<c ')));
  });

  test('refuses a bad sheet and keeps the one in progress', () async {
    final sink = _Bytes();
    final writer = XlsxStreamWriter(sink);
    final sheet = writer.addSheet('One');
    expect(() => writer.addSheet('one'), throwsArgumentError);
    expect(() => writer.addSheet('a/b'), throwsArgumentError);
    expect(() => writer.addSheet('Two', freezeRows: -1), throwsArgumentError);
    expect(
      () => writer.addSheet(
        'Two',
        printSetup: const XlsxPrintSetup(repeatRows: -1),
      ),
      throwsArgumentError,
    );
    sheet.addRow(const <XlsxCell?>[XlsxText('a')]);
    writer.addSheet('Two');
    await writer.close();
    expect(_read(sink).keys, contains('xl/worksheets/sheet2.xml'));
  });

  test('refuses use after a sheet or the writer is done', () async {
    final writer = XlsxStreamWriter(_Bytes());
    await expectLater(writer.close(), throwsStateError);
    final first = writer.addSheet('One');
    writer.addSheet('Two');
    expect(() => first.addRow(const <XlsxCell?>[]), throwsStateError);
    await writer.close();
    expect(() => writer.addSheet('Three'), throwsStateError);
    await expectLater(writer.close(), throwsStateError);
  });

  test('works with a stream sink', () async {
    final controller = StreamController<List<int>>();
    final bytes = controller.stream.fold(
      <int>[],
      (all, chunk) => all..addAll(chunk),
    );
    final writer = XlsxStreamWriter(controller)..addSheet('One');
    await writer.close();
    expect(ZipDecoder().decodeBytes(await bytes, verify: true), isNotEmpty);
  });

  test('the buffered deflate used without dart:io gives raw deflate', () {
    final out = <int>[];
    buffered.deflateSink(out.addAll)
      ..add(utf8.encode('hello '))
      ..add(utf8.encode('hello'))
      ..close();
    expect(utf8.decode(Inflate(out).getBytes()), 'hello hello');
  });
}
