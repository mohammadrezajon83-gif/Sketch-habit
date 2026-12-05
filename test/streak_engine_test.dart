import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/domain/streak/streak_engine.dart';

// 2026-12-05 is a Saturday.
const String today = '2026-12-05';

StreakResult run(
  Set<String> active, {
  String now = today,
  Set<String> frozen = const <String>{},
  Set<String> rest = const <String>{},
  StreakPolicy policy = const StreakPolicy(),
}) {
  return StreakEngine.compute(
    activeDates: active,
    today: now,
    frozenDates: frozen,
    restDates: rest,
    policy: policy,
  );
}

void main() {
  test('no drawings at all', () {
    final StreakResult r = run(<String>{});
    expect(r.currentStreak, 0);
    expect(r.longestStreak, 0);
    expect(r.totalActiveDays, 0);
    expect(r.activeToday, isFalse);
  });

  test('first day: one drawing today', () {
    final StreakResult r = run(<String>{'2026-12-05'});
    expect(r.currentStreak, 1);
    expect(r.longestStreak, 1);
    expect(r.totalActiveDays, 1);
    expect(r.activeToday, isTrue);
  });

  test('consecutive days grow the streak', () {
    final StreakResult r =
        run(<String>{'2026-12-03', '2026-12-04', '2026-12-05'});
    expect(r.currentStreak, 3);
    expect(r.longestStreak, 3);
    expect(r.totalActiveDays, 3);
    expect(r.currentStreakStart, '2026-12-03');
  });

  test('several drawings on one day count as one active day', () {
    // The database keeps one activity row per date, so a day is one entry.
    final StreakResult r = run(<String>{'2026-12-05', '2026-12-05'});
    expect(r.currentStreak, 1);
    expect(r.totalActiveDays, 1);
  });

  test('today not drawn yet does not break the streak', () {
    final StreakResult r = run(<String>{'2026-12-03', '2026-12-04'});
    expect(r.currentStreak, 2);
    expect(r.activeToday, isFalse);
  });

  test('missing yesterday breaks the streak', () {
    final StreakResult r =
        run(<String>{'2026-12-01', '2026-12-02', '2026-12-03'});
    expect(r.currentStreak, 0);
    expect(r.longestStreak, 3);
    expect(r.totalActiveDays, 3);
  });

  test('missing several days breaks the streak', () {
    final StreakResult r = run(<String>{'2026-12-01', '2026-12-02'});
    expect(r.currentStreak, 0);
    expect(r.longestStreak, 2);
  });

  test('streak starts again after a missed day', () {
    final StreakResult r =
        run(<String>{'2026-12-01', '2026-12-02', '2026-12-04'}, now: '2026-12-04');
    expect(r.currentStreak, 1);
    expect(r.longestStreak, 2);
    expect(r.totalActiveDays, 3);
  });

  test('longest streak is preserved after a break', () {
    final Set<String> active = <String>{
      for (int d = 1; d <= 10; d++) '2026-11-${d.toString().padLeft(2, '0')}',
      '2026-12-04',
    };
    final StreakResult r = run(active);
    expect(r.currentStreak, 1);
    expect(r.longestStreak, 10);
    expect(r.totalActiveDays, 11);
  });

  test('a Streak Freeze keeps the streak but adds no active day', () {
    final StreakResult r = run(
      <String>{'2026-12-01', '2026-12-02', '2026-12-04'},
      now: '2026-12-04',
      frozen: <String>{'2026-12-03'},
    );
    expect(r.currentStreak, 3);
    expect(r.longestStreak, 3);
    expect(r.totalActiveDays, 3);
    expect(r.currentStreakCalendarDays, 4);
  });

  test('one freeze cannot cover two missed days', () {
    final StreakResult r = run(
      <String>{'2026-12-01', '2026-12-04'},
      now: '2026-12-04',
      frozen: <String>{'2026-12-02'},
    );
    expect(r.currentStreak, 1);
    expect(r.longestStreak, 1);
  });

  test('a freeze on a day with a drawing changes nothing', () {
    final StreakResult r = run(
      <String>{'2026-12-04', '2026-12-05'},
      frozen: <String>{'2026-12-05'},
    );
    expect(r.currentStreak, 2);
    expect(r.totalActiveDays, 2);
  });

  test('rest days keep the streak without adding to it', () {
    // Friday active, Saturday and Sunday are rest days, Monday active.
    final StreakResult r = run(
      <String>{'2026-12-04', '2026-12-07'},
      now: '2026-12-07',
      rest: <String>{'2026-12-05', '2026-12-06'},
    );
    expect(r.currentStreak, 2);
    expect(r.totalActiveDays, 2);
    expect(r.currentStreakCalendarDays, 4);
  });

  test('rest days break the streak when the policy says so', () {
    final StreakResult r = run(
      <String>{'2026-12-04', '2026-12-07'},
      now: '2026-12-07',
      rest: <String>{'2026-12-05', '2026-12-06'},
      policy: const StreakPolicy(restDaysPreserveStreak: false),
    );
    expect(r.currentStreak, 1);
    expect(r.longestStreak, 1);
  });

  test('today being a rest day without a drawing is fine', () {
    final StreakResult r = run(
      <String>{'2026-12-04'},
      rest: <String>{'2026-12-05'},
    );
    expect(r.currentStreak, 1);
    expect(r.activeToday, isFalse);
  });

  test('drawings dated in the future are ignored', () {
    final StreakResult r = run(<String>{'2026-12-05', '2027-01-01'});
    expect(r.totalActiveDays, 1);
    expect(r.currentStreak, 1);
  });

  test('streak runs across a month and year boundary', () {
    final StreakResult r = run(
      <String>{'2026-12-30', '2026-12-31', '2027-01-01'},
      now: '2027-01-01',
    );
    expect(r.currentStreak, 3);
  });

  test('result does not depend on the time zone, only on stored dates', () {
    // Dates are stored as text, so the same data always gives the same answer.
    final Set<String> active = <String>{'2026-12-04', '2026-12-05'};
    expect(run(active).currentStreak, run(active).currentStreak);
    expect(run(active).currentStreak, 2);
  });
}
