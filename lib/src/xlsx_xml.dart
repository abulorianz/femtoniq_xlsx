/// The namespace of the main spreadsheet parts.
const String spreadsheetNamespace =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

// What XML 1.0 cannot hold at all.
final RegExp _notXml = RegExp(
  r'[\x00-\x08\x0B\x0C\x0E-\x1F\uD800-\uDFFF￾￿]',
  unicode: true,
);

// Excel reads `_x0041_` as the character U+0041; a typed one stays typed.
final RegExp _excelEscape = RegExp(r'_(?=x[0-9A-Fa-f]{4}_)');

/// [text] made safe for an XML element or attribute.
String escapeXml(String text) => text
    .replaceAll(_notXml, '')
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll(_excelEscape, '_x005F_')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
