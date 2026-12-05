import '../../core/utils/date_utils.dart';

/// "2026-12-05" -> "2026-12"
String monthKeyOf(String date) => date.substring(0, 7);

String monthKeyFromDate(DateTime date) {
  final String y = date.year.toString().padLeft(4, '0');
  final String m = date.month.toString().padLeft(2, '0');
  return '$y-$m';
}

/// The last [count] months ending with the month of [today], oldest first.
List<String> lastMonthKeys(String today, int count) {
  final DateTime t = dateFromKey(today);
  return <String>[
    for (int i = count - 1; i >= 0; i--)
      monthKeyFromDate(DateTime(t.year, t.month - i)),
  ];
}

/// The Monday of the week that contains [date] (weeks run Monday to Sunday).
String weekStartKey(String date) {
  return addDaysToKey(date, -(weekdayOfKey(date) - 1));
}

/// The Mondays of the last [count] weeks, oldest first.
List<String> lastWeekStarts(String today, int count) {
  final String current = weekStartKey(today);
  return <String>[
    for (int i = count - 1; i >= 0; i--) addDaysToKey(current, -7 * i),
  ];
}

/// Heatmap intensity: 0 none, 1 light, 2 moderate, 3 high.
int heatLevel(int drawingCount) {
  if (drawingCount <= 0) return 0;
  if (drawingCount == 1) return 1;
  if (drawingCount <= 3) return 2;
  return 3;
}
