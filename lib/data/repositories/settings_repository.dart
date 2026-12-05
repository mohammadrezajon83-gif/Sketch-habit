import 'package:sqflite/sqflite.dart';

import 'drawing_repository.dart';

/// Names of values stored in the app_settings table.
class SettingKeys {
  SettingKeys._();

  static const String longestStreakRecord = 'longest_streak_record';
  static const String restDaysPreserve = 'rest_days_preserve_streak';
  static const String freezeInitial = 'freeze_initial';
  static const String freezeMax = 'freeze_max';
  static const String freezeWindow = 'freeze_window_days';
  static const String freezeEarnEvery = 'freeze_earn_every_days';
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

/// Rest days and the rest-day streak policy.
class SettingsRepository {
  SettingsRepository(this._dbProvider);

  final DatabaseProvider _dbProvider;

  /// Monday = 1 ... Sunday = 7.
  Future<Set<int>> getRestWeekdays() async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows =
        await db.query('rest_days', columns: <String>['weekday']);
    return rows.map((Map<String, Object?> r) => r['weekday'] as int).toSet();
  }

  Future<void> setRestWeekday(int weekday, bool enabled) async {
    final Database db = await _dbProvider();
    if (enabled) {
      await db.insert(
        'rest_days',
        <String, Object?>{'weekday': weekday},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await db.delete(
        'rest_days',
        where: 'weekday = ?',
        whereArgs: <Object?>[weekday],
      );
    }
  }

  Future<bool> getRestPreservesStreak() async {
    final Database db = await _dbProvider();
    return (await SettingsStore.get(db, SettingKeys.restDaysPreserve)) != '0';
  }

  Future<void> setRestPreservesStreak(bool value) async {
    final Database db = await _dbProvider();
    await SettingsStore.set(
      db,
      SettingKeys.restDaysPreserve,
      value ? '1' : '0',
    );
  }
}
