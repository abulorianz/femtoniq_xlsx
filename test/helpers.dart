import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:femtoniq_xlsx_writer/femtoniq_xlsx_writer.dart';

/// Every part of the workbook holding [sheets], by path.
Map<String, String> partsOf(List<XlsxSheet> sheets) => <String, String>{
  for (final file in ZipDecoder().decodeBytes(encodeXlsx(sheets)))
    file.name: utf8.decode(file.content as List<int>),
};

/// The first worksheet of a workbook holding [sheet].
String worksheetOf(XlsxSheet sheet) =>
    partsOf(<XlsxSheet>[sheet])['xl/worksheets/sheet1.xml']!;
