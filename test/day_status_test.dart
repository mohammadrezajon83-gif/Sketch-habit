import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/domain/streak/day_status.dart';
import 'package:sketch_habit/domain/streak/streak_engine.dart';

// 2026-12-05 is a Saturday.
const String today = '2026-12-05';

DayStatus status(
  String day, {
  Set<String> active = const <String>{},
  Set<String> frozen = const <String>{},
  Set<String> rest = const <String>{},
  StreakPolicy policy = const StreakPolicy(),
  String? first,
}) {
  return dayStatusFor(
    day: day,
    today: today,
    activeDates: active,
    frozenDates: frozen,
    restDates: rest,
    policy: policy,
    firstActiveDate: first,
  );
}

void main() {
  test('a day with a drawing is active', () {
    expect(
      status('2026-12-03', active: {'2026-12-03'}, first: '2026-12-03'),
      DayStatus.active,
    );
  });

  test('a frozen day is frozen', () {
    expect(
      status('2026-12-04', frozen: {'2026-12-04'}, first: '2026-12-01'),
      DayStatus.frozen,
    );
  });

  test('a drawing wins over a freeze on the same day', () {
    expect(
      status(
        '2026-12-04',
        active: {'2026-12-04'},
        frozen: {'2026-12-04'},
        first: '2026-12-04',
      ),
      DayStatus.active,
    );
  });

  test('a rest day is a rest day when the policy keeps the streak', () {
    expect(
      status('2026-12-04', rest: {'2026-12-04'}, first: '2026-12-01'), // Friday
      DayStatus.rest,
    );
  });

  test('a rest day is just a normal day when the policy is off', () {
    expect(
      status(
        '2026-12-04',
        rest: {'2026-12-04'},
        policy: const StreakPolicy(restDaysPreserveStreak: false),
        first: '2026-12-01',
      ),
      DayStatus.missed,
    );
  });

  test('a past day without a drawing is missed', () {
    expect(status('2026-12-03', first: '2026-12-01'), DayStatus.missed);
  });

  test('days before the first drawing are not missed', () {
    expect(status('2026-11-20', first: '2026-12-01'), DayStatus.none);
    expect(status('2026-12-03'), DayStatus.none);
  });

  test('today without a drawing is pending, not missed', () {
    expect(status(today, first: '2026-12-01'), DayStatus.pending);
  });

  test('future days have no status', () {
    expect(status('2026-12-06', first: '2026-12-01'), DayStatus.none);
  });
}
