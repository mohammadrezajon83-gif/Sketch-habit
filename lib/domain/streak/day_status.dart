import '../../core/utils/date_utils.dart';
import 'streak_engine.dart';

/// How one calendar day is shown in the activity calendar.
enum DayStatus {
  /// At least one drawing was saved.
  active,

  /// Protected by a Streak Freeze.
  frozen,

  /// A weekly rest day (only when rest days keep the streak).
  rest,

  /// A past day without a drawing, after the very first drawing.
  missed,

  /// Today, with no drawing yet. Not a miss, the day is not over.
  pending,

  /// Future days, or days before the first drawing.
  none,
}

/// Pure function, same rules as the streak engine.
DayStatus dayStatusFor({
  required String day,
  required String today,
  required Set<String> activeDates,
  required Set<String> frozenDates,
  required Set<int> restWeekdays,
  required StreakPolicy policy,
  required String? firstActiveDate,
}) {
  if (day.compareTo(today) > 0) return DayStatus.none;
  if (activeDates.contains(day)) return DayStatus.active;
  if (frozenDates.contains(day)) return DayStatus.frozen;
  if (policy.restDaysPreserveStreak &&
      restWeekdays.contains(weekdayOfKey(day))) {
    return DayStatus.rest;
  }
  if (day == today) return DayStatus.pending;
  if (firstActiveDate == null || day.compareTo(firstActiveDate) < 0) {
    return DayStatus.none;
  }
  return DayStatus.missed;
}
