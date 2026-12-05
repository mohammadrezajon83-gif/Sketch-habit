import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/streak/streak_engine.dart';
import 'drawing_repository.dart';
import 'settings_repository.dart';

class StreakSummary {
  const StreakSummary({
    required this.result,
    required this.longestRecord,
    required this.today,
    required this.activeDates,
    required this.frozenDates,
    required this.restWeekdays,
    required this.policy,
    required this.firstActiveDate,
  });

  final StreakResult result;

  /// Personal best. DATA-CORRECTION POLICY: this record only ever goes up.
  /// Editing or deleting drawings later never lowers it.
  final int longestRecord;

  final String today;

  /// Raw data, used by the calendar to colour each day.
  final Set<String> activeDates;
  final Set<String> frozenDates;
  final Set<int> restWeekdays;
  final StreakPolicy policy;
  final String? firstActiveDate;
}

/// Reads activity, freezes and rest days, then asks the pure engine.
class StreakRepository {
  StreakRepository(this._dbProvider);

  final DatabaseProvider _dbProvider;

  Future<StreakSummary> load({String? today}) async {
    final Database db = await _dbProvider();
    final String todayDate = today ?? todayKey();

    final List<Map<String, Object?>> activeRows =
        await db.query('drawing_activities', columns: <String>['activity_date']);
    final List<Map<String, Object?>> frozenRows =
        await db.query('streak_freezes', columns: <String>['protected_date']);
    final List<Map<String, Object?>> restRows =
        await db.query('rest_days', columns: <String>['weekday']);

    final String? policyValue =
        await SettingsStore.get(db, SettingKeys.restDaysPreserve);
    final StreakPolicy policy =
        StreakPolicy(restDaysPreserveStreak: policyValue != '0');

    final Set<String> activeDates = activeRows
        .map((Map<String, Object?> r) => r['activity_date'] as String)
        .toSet();
    final Set<String> frozenDates = frozenRows
        .map((Map<String, Object?> r) => r['protected_date'] as String)
        .toSet();
    final Set<int> restWeekdays =
        restRows.map((Map<String, Object?> r) => r['weekday'] as int).toSet();

    final StreakResult result = StreakEngine.compute(
      activeDates: activeDates,
      frozenDates: frozenDates,
      restWeekdays: restWeekdays,
      today: todayDate,
      policy: policy,
    );

    final int stored =
        await SettingsStore.getInt(db, SettingKeys.longestStreakRecord, 0);
    final int record =
        result.longestStreak > stored ? result.longestStreak : stored;
    if (record != stored) {
      await SettingsStore.set(db, SettingKeys.longestStreakRecord, '$record');
    }

    String? firstActive;
    for (final String date in activeDates) {
      if (date.compareTo(todayDate) > 0) continue;
      if (firstActive == null || date.compareTo(firstActive) < 0) {
        firstActive = date;
      }
    }

    return StreakSummary(
      result: result,
      longestRecord: record,
      today: todayDate,
      activeDates: activeDates,
      frozenDates: frozenDates,
      restWeekdays: restWeekdays,
      policy: policy,
      firstActiveDate: firstActive,
    );
  }
}
