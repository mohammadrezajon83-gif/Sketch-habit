import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/streak/freeze_inventory.dart';
import '../../domain/streak/streak_engine.dart';
import 'drawing_repository.dart';
import 'settings_repository.dart';

int _clampInt(int value, int low, int high) {
  if (value < low) return low;
  if (value > high) return high;
  return value;
}

/// What the user can configure about Streak Freezes.
class FreezeSettings {
  const FreezeSettings({
    this.initialFreezes = 2,
    this.maxStoredFreezes = 5,
    this.recoveryWindowDays = 2,
    this.earnEveryStreakDays = 7,
  });

  /// Freezes you start with.
  final int initialFreezes;

  /// You can never store more than this many.
  final int maxStoredFreezes;

  /// A missed day can be protected up to this many days later.
  final int recoveryWindowDays;

  /// Earn one freeze each time your streak grows by this many days.
  /// 0 means: earning is switched off.
  final int earnEveryStreakDays;

  FreezeSettings normalized() {
    return FreezeSettings(
      initialFreezes: _clampInt(initialFreezes, 0, 20),
      maxStoredFreezes: _clampInt(maxStoredFreezes, 0, 20),
      recoveryWindowDays: _clampInt(recoveryWindowDays, 0, 7),
      earnEveryStreakDays: _clampInt(earnEveryStreakDays, 0, 60),
    );
  }

  FreezeSettings copyWith({
    int? initialFreezes,
    int? maxStoredFreezes,
    int? recoveryWindowDays,
    int? earnEveryStreakDays,
  }) {
    return FreezeSettings(
      initialFreezes: initialFreezes ?? this.initialFreezes,
      maxStoredFreezes: maxStoredFreezes ?? this.maxStoredFreezes,
      recoveryWindowDays: recoveryWindowDays ?? this.recoveryWindowDays,
      earnEveryStreakDays: earnEveryStreakDays ?? this.earnEveryStreakDays,
    );
  }
}

class FreezeStatus {
  const FreezeStatus({
    required this.available,
    required this.settings,
    required this.usedDates,
    required this.earnedCount,
  });

  final int available;
  final FreezeSettings settings;

  /// Days protected by a freeze, newest first.
  final List<String> usedDates;

  /// How many freezes were earned so far.
  final int earnedCount;
}

class FreezeRepository {
  FreezeRepository(this._dbProvider);

  final DatabaseProvider _dbProvider;

  Future<FreezeSettings> loadSettings() async {
    final Database db = await _dbProvider();
    return _loadSettings(db);
  }

  Future<void> saveSettings(FreezeSettings settings) async {
    final FreezeSettings s = settings.normalized();
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      await SettingsStore.set(txn, SettingKeys.freezeInitial, '${s.initialFreezes}');
      await SettingsStore.set(txn, SettingKeys.freezeMax, '${s.maxStoredFreezes}');
      await SettingsStore.set(txn, SettingKeys.freezeWindow, '${s.recoveryWindowDays}');
      await SettingsStore.set(
        txn,
        SettingKeys.freezeEarnEvery,
        '${s.earnEveryStreakDays}',
      );
    });
  }

  Future<FreezeStatus> status() async {
    final Database db = await _dbProvider();
    final FreezeSettings settings = await _loadSettings(db);
    final int stock = await _currentStock(db, settings);
    final List<Map<String, Object?>> used = await db.query(
      'streak_freezes',
      columns: <String>['protected_date'],
      orderBy: 'protected_date DESC',
    );
    final List<Map<String, Object?>> grants =
        await db.rawQuery('SELECT COUNT(*) FROM freeze_grants');
    return FreezeStatus(
      available: stock,
      settings: settings,
      usedDates: used
          .map((Map<String, Object?> r) => r['protected_date'] as String)
          .toList(),
      earnedCount: Sqflite.firstIntValue(grants) ?? 0,
    );
  }

  /// Gives the freezes the user has earned with the CURRENT streak.
  /// Safe to call again and again: each milestone of each streak is paid once.
  Future<void> awardEarnedFreezes(StreakResult result) async {
    final Database db = await _dbProvider();
    final FreezeSettings settings = await _loadSettings(db);
    final int every = settings.earnEveryStreakDays;
    final String? start = result.currentStreakStart;
    if (every <= 0 || start == null || result.currentStreak < every) return;

    await db.transaction((Transaction txn) async {
      for (int milestone = every;
          milestone <= result.currentStreak;
          milestone += every) {
        await txn.insert(
          'freeze_grants',
          <String, Object?>{
            'grant_key': 'streak:$start:$milestone',
            'reason': 'streak_milestone',
            'granted_at': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  /// Uses ONE freeze to protect [date]. Only called after the user confirms.
  /// A freeze never creates a drawing and never counts as a drawing day.
  Future<void> useFreeze(String date, {String? today}) async {
    final String todayDate = today ?? todayKey();
    final Database db = await _dbProvider();

    await db.transaction((Transaction txn) async {
      if (!isValidDateKey(date)) {
        throw const FreezeException(FreezeError.invalidDate);
      }
      final FreezeSettings settings = await _loadSettings(txn);

      final String oldest = addDaysToKey(todayDate, -settings.recoveryWindowDays);
      final String newest = addDaysToKey(todayDate, 1);
      if (date.compareTo(oldest) < 0) {
        throw FreezeException(
          FreezeError.tooOld,
          windowDays: settings.recoveryWindowDays,
        );
      }
      if (date.compareTo(newest) > 0) {
        throw const FreezeException(FreezeError.tooEarly);
      }

      final List<Map<String, Object?>> drawn = await txn.query(
        'drawing_activities',
        where: 'activity_date = ?',
        whereArgs: <Object?>[date],
        limit: 1,
      );
      if (drawn.isNotEmpty) {
        throw const FreezeException(FreezeError.alreadyDrawn);
      }

      final List<Map<String, Object?>> frozen = await txn.query(
        'streak_freezes',
        where: 'protected_date = ?',
        whereArgs: <Object?>[date],
        limit: 1,
      );
      if (frozen.isNotEmpty) {
        throw const FreezeException(FreezeError.alreadyFrozen);
      }

      final List<Map<String, Object?>> restRows = await txn.query(
        'rest_days',
        where: 'weekday = ?',
        whereArgs: <Object?>[weekdayOfKey(date)],
        limit: 1,
      );
      final bool restPreserves =
          (await SettingsStore.get(txn, SettingKeys.restDaysPreserve)) != '0';
      if (restRows.isNotEmpty && restPreserves) {
        throw const FreezeException(FreezeError.restDay);
      }

      final List<Map<String, Object?>> firstRows = await txn.rawQuery(
        'SELECT MIN(activity_date) AS min_date FROM drawing_activities',
      );
      final String? firstDrawing = firstRows.first['min_date'] as String?;
      if (firstDrawing == null || date.compareTo(firstDrawing) < 0) {
        throw const FreezeException(FreezeError.nothingToProtect);
      }

      final int stock = await _currentStock(txn, settings);
      if (stock <= 0) {
        throw const FreezeException(FreezeError.noFreezes);
      }

      await txn.insert(
        'streak_freezes',
        <String, Object?>{
          'protected_date': date,
          'used_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
  }

  Future<FreezeSettings> _loadSettings(DatabaseExecutor ex) async {
    const FreezeSettings defaults = FreezeSettings();
    return FreezeSettings(
      initialFreezes: await SettingsStore.getInt(
        ex,
        SettingKeys.freezeInitial,
        defaults.initialFreezes,
      ),
      maxStoredFreezes: await SettingsStore.getInt(
        ex,
        SettingKeys.freezeMax,
        defaults.maxStoredFreezes,
      ),
      recoveryWindowDays: await SettingsStore.getInt(
        ex,
        SettingKeys.freezeWindow,
        defaults.recoveryWindowDays,
      ),
      earnEveryStreakDays: await SettingsStore.getInt(
        ex,
        SettingKeys.freezeEarnEvery,
        defaults.earnEveryStreakDays,
      ),
    ).normalized();
  }

  Future<int> _currentStock(DatabaseExecutor ex, FreezeSettings s) async {
    final List<Map<String, Object?>> grants =
        await ex.query('freeze_grants', columns: <String>['granted_at']);
    final List<Map<String, Object?>> uses =
        await ex.query('streak_freezes', columns: <String>['used_at']);
    final List<FreezeEvent> events = <FreezeEvent>[
      for (final Map<String, Object?> g in grants)
        FreezeEvent(timestamp: g['granted_at'] as String, isGrant: true),
      for (final Map<String, Object?> u in uses)
        FreezeEvent(timestamp: u['used_at'] as String, isGrant: false),
    ];
    return computeFreezeStock(
      initial: s.initialFreezes,
      maxStored: s.maxStoredFreezes,
      events: events,
    );
  }
}
