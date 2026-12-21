/// Which number formats are dates, and the day an Excel number stands for.
library;

/// How a number format shows a value.
enum NumberKind { number, date, dateTime }

/// Built-in formats that show a date or a time. 27–36 and 50–58 are the
/// East Asian date formats. 46, `[h]:mm:ss`, is a duration and stays a
/// number.
NumberKind builtInKind(int id) {
  if ((id >= 14 && id <= 17) ||
      (id >= 27 && id <= 31) ||
      id == 34 ||
      id == 35 ||
      id == 36 ||
      (id >= 50 && id <= 58)) {
    return NumberKind.date;
  }
  if ((id >= 18 && id <= 22) || id == 32 || id == 33 || id == 45 || id == 47) {
    return NumberKind.dateTime;
  }
  return NumberKind.number;
}

/// How the custom format [code] shows a number, judged by its first section.
///
/// Quoted text, escaped characters, colors and locale tags are set aside
/// first. Elapsed time such as `[h]:mm` is a duration and stays a number.
NumberKind customKind(String code) {
  final section = _firstSection(code);
  final letters = StringBuffer();
  var i = 0;
  while (i < section.length) {
    final char = section[i];
    if (char == '"') {
      final close = section.indexOf('"', i + 1);
      i = close < 0 ? section.length : close + 1;
      continue;
    }
    if (char == r'\' || char == '_' || char == '*') {
      i += 2;
      continue;
    }
    if (char == '[') {
      final close = section.indexOf(']', i + 1);
      final inside = close < 0 ? '' : section.substring(i + 1, close);
      if (RegExp(r'^(h+|m+|s+)$', caseSensitive: false).hasMatch(inside)) {
        return NumberKind.number;
      }
      i = close < 0 ? section.length : close + 1;
      continue;
    }
    letters.write(char.toLowerCase());
    i++;
  }
  final plain = letters
      .toString()
      .replaceAll(RegExp('e[+-]'), '') // scientific, such as 0.00E+00
      .replaceAll('am/pm', 'h')
      .replaceAll('a/p', 'h');
  if (plain == 'general' || plain.contains('general')) return NumberKind.number;
  final hasTime = plain.contains('h') || plain.contains('s');
  final hasDate =
      plain.contains('y') ||
      plain.contains('d') ||
      plain.contains('e') ||
      (plain.contains('m') && !hasTime);
  if (hasTime) return NumberKind.dateTime;
  if (hasDate) return NumberKind.date;
  return NumberKind.number;
}

String _firstSection(String code) {
  var inQuote = false;
  for (var i = 0; i < code.length; i++) {
    final char = code[i];
    if (char == '"') inQuote = !inQuote;
    if (char == r'\' && !inQuote) {
      i++;
      continue;
    }
    if (char == ';' && !inQuote) return code.substring(0, i);
  }
  return code;
}

const int _millisecondsPerDay = 86400000;

/// Excel's largest date, 9999-12-31, in the 1900 system.
const int _lastSerial = 2958465;

/// The clock time of the Excel number [serial], read as UTC fields, or
/// `null` when it is no day Excel can show. [serial] is plain decimal text.
///
/// In the 1900 system day 60 is 1900-02-29, a day that never was; it and
/// numbers below 1 are left as numbers. In the 1904 system day 0 is
/// 1904-01-01.
DateTime? dateOfSerial(String serial, {required bool date1904}) {
  if (serial.startsWith('-')) return null;
  final point = serial.indexOf('.');
  if ((point < 0 ? serial.length : point) > 7) return null;
  final days = int.parse(point < 0 ? serial : serial.substring(0, point));
  final fraction = point < 0
      ? 0.0
      : double.parse('0${serial.substring(point)}');
  var milliseconds = (fraction * _millisecondsPerDay).round();
  var wholeDays = days;
  if (milliseconds == _millisecondsPerDay) {
    wholeDays++;
    milliseconds = 0;
  }
  final DateTime epoch;
  if (date1904) {
    if (wholeDays > _lastSerial - 1462) return null;
    epoch = DateTime.utc(1904);
  } else {
    if (wholeDays < 1 || wholeDays == 60 || wholeDays > _lastSerial) {
      return null;
    }
    epoch = wholeDays < 60
        ? DateTime.utc(1899, 12, 31)
        : DateTime.utc(1899, 12, 30);
  }
  // Days are added as calendar days in UTC, so no daylight saving applies.
  return DateTime.utc(
    epoch.year,
    epoch.month,
    epoch.day + wholeDays,
  ).add(Duration(milliseconds: milliseconds));
}
