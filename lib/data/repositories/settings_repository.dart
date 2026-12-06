import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/stats/stats_helpers.dart';
import '../../domain/streak/rest_day_rules.dart';
import 'drawing_repository.dart';

/// Names of values stored in the app_settings table.
class SettingKeys {
  SettingKeys._();

  static const String longestStreakRecord = 'longest_streak_record';
  static const String freezeBonusUnlockedAt = 'freeze_bonus_unlocked_at';
  static const String dailyPromptDate = 'daily_prompt_date';
  static const String dailyPromptId = 'daily_prompt_id';
  static const String dailyPromptSalt = 'daily_prompt_salt';
}

/// Small helpers for the app_settings table. Work with a Database or a
/// Transaction.
class SettingsStore {
  SettingsStore._();

  static Future<String?> get(DatabaseExecutor db, String key) async {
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

  static Future<void> set(DatabaseExecutor db, String key, String value) async {
    await db.insert(
      'app_settings',
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<int> getInt(
    DatabaseExecutor db,
    String key,
    int fallback,
  ) async {
    return int.tryParse(await get(db, key) ?? '') ?? fallback;
  }
}

/// The weekly rest day: one per week, then locked until the next week.
class SettingsRepository {
  SettingsRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  /// Every rest day ever chosen.
  Future<Set<String>> getRestDates() async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows =
        await db.query('weekly_rest_days', columns: <String>['rest_date']);
    return rows.map((Map<String, Object?> r) => r['rest_date'] as String).toSet();
  }

  /// The rest day of the week that starts on [weekStart], or null.
  Future<String?> getRestDateForWeek(String weekStart) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'weekly_rest_days',
      columns: <String>['rest_date'],
      where: 'week_start = ?',
      whereArgs: <Object?>[weekStart],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['rest_date'] as String?;
  }

  /// Chooses the rest day of the current week. Throws RestDayException when
  /// the rules do not allow it (see checkRestDayChoice).
  Future<void> chooseRestDate(String date, {String? today}) async {
    final String todayDate = today ?? todayKey(_now());
    if (!isValidDateKey(date)) {
      throw const RestDayException(RestDayError.invalidDate);
    }
    final String week = weekStartKey(date);
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> existing = await txn.query(
        'weekly_rest_days',
        where: 'week_start = ?',
        whereArgs: <Object?>[week],
        limit: 1,
      );
      final RestDayError? problem = checkRestDayChoice(
        date: date,
        today: todayDate,
        weekAlreadyHasRestDay: existing.isNotEmpty,
      );
      if (problem != null) throw RestDayException(problem);

      await txn.insert(
        'weekly_rest_days',
        <String, Object?>{
          'week_start': week,
          'rest_date': date,
          'chosen_at': _now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
  }
}
