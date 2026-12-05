import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/core/utils/date_utils.dart';

void main() {
  test('date key is zero padded', () {
    expect(dateKeyFromDate(DateTime(2026, 3, 7)), '2026-03-07');
  });

  test('11:50 PM and 12:10 AM are two consecutive days', () {
    final String late = dateKeyFromDate(DateTime(2026, 12, 4, 23, 50));
    final String early = dateKeyFromDate(DateTime(2026, 12, 5, 0, 10));
    expect(late, '2026-12-04');
    expect(early, '2026-12-05');
    expect(daysBetweenKeys(late, early), 1);
  });

  test('daylight saving never changes the day count (US)', () {
    expect(daysBetweenKeys('2026-03-07', '2026-03-09'), 2);
    expect(addDaysToKey('2026-03-07', 2), '2026-03-09');
    expect(daysBetweenKeys('2026-11-01', '2026-11-02'), 1);
  });

  test('daylight saving never changes the day count (Europe)', () {
    expect(daysBetweenKeys('2026-03-28', '2026-03-30'), 2);
    expect(addDaysToKey('2026-10-24', 2), '2026-10-26');
  });

  test('month, year and leap day boundaries', () {
    expect(addDaysToKey('2026-12-31', 1), '2027-01-01');
    expect(addDaysToKey('2028-02-28', 1), '2028-02-29');
    expect(addDaysToKey('2026-03-01', -1), '2026-02-28');
  });

  test('weekday uses Monday = 1 and Sunday = 7', () {
    expect(weekdayOfKey('2026-12-05'), 6); // Saturday
    expect(weekdayOfKey('2026-12-06'), 7); // Sunday
    expect(weekdayOfKey('2026-12-07'), 1); // Monday
  });

  test('valid date keys', () {
    expect(isValidDateKey('2026-12-05'), isTrue);
    expect(isValidDateKey('2026-1-5'), isFalse);
    expect(isValidDateKey('hello'), isFalse);
  });
}
