import '../strings/app_strings.dart';

/// Calendar-date helpers.
///
/// Dates are stored as text like "2026-12-05": the device's LOCAL calendar
/// date at the moment of drawing. Day maths is done in UTC, so daylight saving
/// time and time zone changes can never shift a day.

final RegExp _dateKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

bool isValidDateKey(String value) => _dateKeyPattern.hasMatch(value);

String dateKeyFromDate(DateTime date) {
  final String y = date.year.toString().padLeft(4, '0');
  final String m = date.month.toString().padLeft(2, '0');
  final String d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime _utcFromKey(String key) {
  final List<String> parts = key.split('-');
  return DateTime.utc(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

/// A local DateTime (midnight) for a date key. Used by date pickers.
DateTime dateFromKey(String key) {
  final List<String> parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

/// The local calendar date of [now] (or of the current moment).
String todayKey([DateTime? now]) => dateKeyFromDate(now ?? DateTime.now());

String addDaysToKey(String key, int days) {
  final DateTime d = _utcFromKey(key);
  return dateKeyFromDate(DateTime.utc(d.year, d.month, d.day + days));
}

/// Number of calendar days from [from] to [to] (negative if [to] is earlier).
int daysBetweenKeys(String from, String to) {
  return _utcFromKey(to).difference(_utcFromKey(from)).inDays;
}

/// Monday = 1 ... Sunday = 7.
int weekdayOfKey(String key) => _utcFromKey(key).weekday;

/// Example: "5 Dec 2026".
String formatDateKey(String key) {
  if (!isValidDateKey(key)) return key;
  final DateTime d = _utcFromKey(key);
  return '${d.day} ${AppStrings.monthsShort[d.month - 1]} ${d.year}';
}
