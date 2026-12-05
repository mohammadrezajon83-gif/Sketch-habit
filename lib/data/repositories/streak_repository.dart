import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/streak/streak_engine.dart';
import 'drawing_repository.dart';

class StreakSummary {
  const StreakSummary({
    required this.result,
    required this.longestRecord,
    required this.today,
  });

  final StreakResult result;

  /// Personal best. DATA-CORRECTION POLICY: this record only ever goes up.
  /// Editing or deleting drawings later never lowers it.
  final int longestRecord;

  final String today;
}

/// Reads activity, freezes and rest days, then asks the pure engine.
class StreakRepository {
  StreakRepository(this._dbProvider);

  final DatabaseProvider _dbProvider;

  static const String recordKey = 'longest_streak_record';
  static const String restPolicyKey = 'rest_days_preserve_streak';

  Future<StreakSummary> load({String? today}) async {
    final Database db = await _dbProvider();
    final String todayDate = today ?? todayKey();

    final List<Map<String, Object?>> activeRows =
        await db.query('drawing_activities', columns: <String>['activity_date']);
    final List<Map<String, Object?>> frozenRows =
        await db.query('streak_freezes', columns: <String>['protected_date']);
    final List<Map<String, Object?>> restRows =
        await db.query('rest_days', columns: <String>['weekday']);

    final String? policyValue = await _getSetting(db, restPolicyKey);
    final StreakPolicy policy =
        StreakPolicy(restDaysPreserveStreak: policyValue != '0');

    final StreakResult result = StreakEngine.compute(
      activeDates: activeRows
          .map((Map<String, Object?> r) => r['activity_date'] as String)
          .toSet(),
      frozenDates: frozenRows
          .map((Map<String, Object?> r) => r['protected_date'] as String)
          .toSet(),
      restWeekdays:
          restRows.map((Map<String, Object?> r) => r['weekday'] as int).toSet(),
      today: todayDate,
      policy: policy,
    );

    final int stored = int.tryParse(await _getSetting(db, recordKey) ?? '') ?? 0;
    final int record =
        result.longestStreak > stored ? result.longestStreak : stored;
    if (record != stored) {
      await _setSetting(db, recordKey, '$record');
    }

    return StreakSummary(
      result: result,
      longestRecord: record,
      today: todayDate,
    );
  }

  Future<String?> _getSetting(Database db, String key) async {
    final List<Map<String, Object?>> rows = await db.query(
      'app_settings',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> _setSetting(Database db, String key, String value) async {
    await db.insert(
      'app_settings',
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
