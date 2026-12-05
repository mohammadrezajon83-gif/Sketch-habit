import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/domain/stats/stats_helpers.dart';

void main() {
  test('month key of a date', () {
    expect(monthKeyOf('2026-12-05'), '2026-12');
  });

  test('last 12 months, oldest first, across a year boundary', () {
    final List<String> months = lastMonthKeys('2026-12-05', 12);
    expect(months.length, 12);
    expect(months.first, '2026-01');
    expect(months.last, '2026-12');

    final List<String> early = lastMonthKeys('2027-02-10', 4);
    expect(early, <String>['2026-11', '2026-12', '2027-01', '2027-02']);
  });

  test('weeks start on Monday', () {
    expect(weekStartKey('2026-12-05'), '2026-11-30'); // Saturday
    expect(weekStartKey('2026-11-30'), '2026-11-30'); // Monday
    expect(weekStartKey('2026-12-06'), '2026-11-30'); // Sunday
    expect(weekStartKey('2026-12-07'), '2026-12-07'); // next Monday
  });

  test('last weeks, oldest first', () {
    final List<String> weeks = lastWeekStarts('2026-12-05', 3);
    expect(weeks, <String>['2026-11-16', '2026-11-23', '2026-11-30']);
  });

  test('heat levels', () {
    expect(heatLevel(0), 0);
    expect(heatLevel(1), 1);
    expect(heatLevel(2), 2);
    expect(heatLevel(3), 2);
    expect(heatLevel(4), 3);
    expect(heatLevel(40), 3);
  });
}
