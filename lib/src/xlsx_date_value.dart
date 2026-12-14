/// How a date is written: as Excel's day number, or as ISO text.
library;

const int _millisecondsPerDay = 86400000;

/// The day Excel counts from. It is right from March 1900 on only, because
/// Excel treats 1900 as a leap year.
final DateTime _epoch = DateTime.utc(1899, 12, 30);

/// Excel's number for the calendar day of [value], plus the fraction of the
/// day when [withTime] is set. `null` outside what Excel holds correctly:
/// before 1900-03-01 or after 9999-12-31.
String? excelSerial(DateTime value, {required bool withTime}) {
  final year = value.year;
  if (year < 1900 || year > 9999 || (year == 1900 && value.month < 3)) {
    return null;
  }
  // In UTC, so a daylight saving change never shortens a day.
  final days = DateTime.utc(
    year,
    value.month,
    value.day,
  ).difference(_epoch).inDays;
  if (!withTime) return '$days';
  final milliseconds = DateTime.utc(
    1970,
    1,
    1,
    value.hour,
    value.minute,
    value.second,
    value.millisecond,
  ).millisecondsSinceEpoch;
  return milliseconds == 0
      ? '$days'
      : '${days + milliseconds / _millisecondsPerDay}';
}

/// `yyyy-mm-dd`.
String isoDate(DateTime value) =>
    '${_pad(value.year, 4)}-${_pad(value.month, 2)}-${_pad(value.day, 2)}';

/// `yyyy-mm-dd hh:mm`, with seconds and milliseconds only when not zero.
String isoDateTime(DateTime value) {
  final time = '${_pad(value.hour, 2)}:${_pad(value.minute, 2)}';
  final milliseconds = value.millisecond == 0
      ? ''
      : '.${_pad(value.millisecond, 3)}';
  final seconds = value.second == 0 && value.millisecond == 0
      ? ''
      : ':${_pad(value.second, 2)}$milliseconds';
  return '${isoDate(value)} $time$seconds';
}

String _pad(int number, int width) => '$number'.padLeft(width, '0');
