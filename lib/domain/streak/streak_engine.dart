import '../../core/utils/date_utils.dart';

/// Streak rules that the user can choose.
class StreakPolicy {
  const StreakPolicy({this.restDaysPreserveStreak = true});

  /// true: a weekly rest day keeps the streak alive (but adds nothing).
  /// false: a rest day without a drawing breaks the streak like any other day.
  final bool restDaysPreserveStreak;
}

class StreakResult {
  const StreakResult({
    required this.currentStreak,
    required this.longestStreak,
    required this.totalActiveDays,
    required this.currentStreakCalendarDays,
    required this.currentStreakStart,
    required this.activeToday,
  });

  /// Number of ACTIVE drawing days in the current streak.
  final int currentStreak;

  /// Longest streak found in the data, using the same rules.
  final int longestStreak;

  /// All days with at least one drawing (never reset by a broken streak).
  final int totalActiveDays;

  /// Calendar days the current streak spans, including rest and freeze days.
  final int currentStreakCalendarDays;

  /// First active day of the current streak, or null when there is none.
  final String? currentStreakStart;

  final bool activeToday;
}

/// Pure, deterministic streak calculation. No database, no clock.
///
/// Rules, day by day from the first drawing until today:
/// - A day with a drawing is ACTIVE: the streak grows by one.
/// - A frozen day (Streak Freeze) keeps the streak, adds nothing.
/// - A weekly rest day keeps the streak, adds nothing (if the policy says so).
/// - Any other past day is MISSED: the streak goes back to zero.
/// - Today without a drawing is not a miss yet: the day is not over.
class StreakEngine {
  StreakEngine._();

  /// [restWeekdays] use Monday = 1 ... Sunday = 7.
  static StreakResult compute({
    required Set<String> activeDates,
    required String today,
    Set<String> frozenDates = const <String>{},
    Set<int> restWeekdays = const <int>{},
    StreakPolicy policy = const StreakPolicy(),
  }) {
    final List<String> active = activeDates
        .where((String d) => d.compareTo(today) <= 0)
        .toList()
      ..sort();

    if (active.isEmpty) {
      return const StreakResult(
        currentStreak: 0,
        longestStreak: 0,
        totalActiveDays: 0,
        currentStreakCalendarDays: 0,
        currentStreakStart: null,
        activeToday: false,
      );
    }

    final Set<String> activeSet = active.toSet();
    final String first = active.first;
    final int span = daysBetweenKeys(first, today);

    int run = 0;
    int longest = 0;
    String? runStart;
    String? runEnd;

    for (int i = 0; i <= span; i++) {
      final String day = addDaysToKey(first, i);
      if (activeSet.contains(day)) {
        if (run == 0) runStart = day;
        run += 1;
        runEnd = day;
        if (run > longest) longest = run;
      } else if (_isProtected(day, frozenDates, restWeekdays, policy)) {
        if (run > 0) runEnd = day;
      } else if (day != today) {
        run = 0;
        runStart = null;
        runEnd = null;
      }
    }

    int calendarDays = 0;
    if (run > 0 && runStart != null && runEnd != null) {
      calendarDays = daysBetweenKeys(runStart, runEnd) + 1;
    }

    return StreakResult(
      currentStreak: run,
      longestStreak: longest,
      totalActiveDays: active.length,
      currentStreakCalendarDays: calendarDays,
      currentStreakStart: run > 0 ? runStart : null,
      activeToday: activeSet.contains(today),
    );
  }

  static bool _isProtected(
    String day,
    Set<String> frozenDates,
    Set<int> restWeekdays,
    StreakPolicy policy,
  ) {
    if (frozenDates.contains(day)) return true;
    if (policy.restDaysPreserveStreak &&
        restWeekdays.contains(weekdayOfKey(day))) {
      return true;
    }
    return false;
  }
}
