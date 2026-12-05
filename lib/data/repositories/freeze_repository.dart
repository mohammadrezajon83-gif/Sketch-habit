import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/streak/freeze_inventory.dart';
import '../../domain/streak/freeze_rules.dart';
import '../../domain/streak/streak_engine.dart';
import 'drawing_repository.dart';
import 'settings_repository.dart';

class FreezeStatus {
  const FreezeStatus({
    required this.available,
    required this.maxStored,
    required this.bonusUnlocked,
    required this.usedDates,
    required this.earnedCount,
  });

  final int available;

  /// The most freezes you can keep right now (3, or 5 after the bonus).
  final int maxStored;

  /// true after a streak of 30 days was reached.
  final bool bonusUnlocked;

  /// Days protected by a freeze, newest first.
  final List<String> usedDates;

  /// How many freezes were earned so far.
  final int earnedCount;
}

/// Streak Freezes with FIXED rules (see FreezeRules).
class FreezeRepository {
  FreezeRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  Future<FreezeStatus> status() async {
    final Database db = await _dbProvider();
    final String? unlockedAt =
        await SettingsStore.get(db, SettingKeys.freezeBonusUnlockedAt);
    final int stock = await _currentStock(db, unlockedAt);
    final List<Map<String, Object?>> used = await db.query(
      'streak_freezes',
      columns: <String>['protected_date'],
      orderBy: 'protected_date DESC',
    );
    final List<Map<String, Object?>> grants =
        await db.rawQuery('SELECT COUNT(*) FROM freeze_grants');
    return FreezeStatus(
      available: stock,
      maxStored: unlockedAt != null
          ? FreezeRules.bonusMaxFreezes
          : FreezeRules.baseMaxFreezes,
      bonusUnlocked: unlockedAt != null,
      usedDates: used
          .map((Map<String, Object?> r) => r['protected_date'] as String)
          .toList(),
      earnedCount: Sqflite.firstIntValue(grants) ?? 0,
    );
  }

  /// Applies the earning rules. Safe to call again and again:
  /// - every [FreezeRules.earnEveryStreakDays] days of the CURRENT streak earn
  ///   one freeze (each milestone of each streak is paid only once)
  /// - the first time the longest streak reaches
  ///   [FreezeRules.bonusUnlockStreakDays], the bigger limit unlocks for good
  Future<void> awardEarnedFreezes(
    StreakResult result, {
    required int longestRecord,
  }) async {
    final Database db = await _dbProvider();

    if (longestRecord >= FreezeRules.bonusUnlockStreakDays) {
      final String? existing =
          await SettingsStore.get(db, SettingKeys.freezeBonusUnlockedAt);
      if (existing == null) {
        await SettingsStore.set(
          db,
          SettingKeys.freezeBonusUnlockedAt,
          _now().toIso8601String(),
        );
      }
    }

    final int every = FreezeRules.earnEveryStreakDays;
    final String? start = result.currentStreakStart;
    if (start == null || result.currentStreak < every) return;

    await db.transaction((Transaction txn) async {
      for (int milestone = every;
          milestone <= result.currentStreak;
          milestone += every) {
        await txn.insert(
          'freeze_grants',
          <String, Object?>{
            'grant_key': 'streak:$start:$milestone',
            'reason': 'streak_milestone',
            'granted_at': _now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  /// Uses ONE freeze to protect [date]. Only called after the user confirms.
  /// A freeze never creates a drawing and never counts as a drawing day.
  Future<void> useFreeze(String date, {String? today}) async {
    final String todayDate = today ?? todayKey(_now());
    final Database db = await _dbProvider();

    await db.transaction((Transaction txn) async {
      if (!isValidDateKey(date)) {
        throw const FreezeException(FreezeError.invalidDate);
      }

      final String oldest =
          addDaysToKey(todayDate, -FreezeRules.recoveryWindowDays);
      final String newest = addDaysToKey(todayDate, 1);
      if (date.compareTo(oldest) < 0) {
        throw const FreezeException(
          FreezeError.tooOld,
          windowDays: FreezeRules.recoveryWindowDays,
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

      final List<Map<String, Object?>> rest = await txn.query(
        'weekly_rest_days',
        where: 'rest_date = ?',
        whereArgs: <Object?>[date],
        limit: 1,
      );
      if (rest.isNotEmpty) {
        throw const FreezeException(FreezeError.restDay);
      }

      final List<Map<String, Object?>> firstRows = await txn.rawQuery(
        'SELECT MIN(activity_date) AS min_date FROM drawing_activities',
      );
      final String? firstDrawing = firstRows.first['min_date'] as String?;
      if (firstDrawing == null || date.compareTo(firstDrawing) < 0) {
        throw const FreezeException(FreezeError.nothingToProtect);
      }

      final String? unlockedAt =
          await SettingsStore.get(txn, SettingKeys.freezeBonusUnlockedAt);
      final int stock = await _currentStock(txn, unlockedAt);
      if (stock <= 0) {
        throw const FreezeException(FreezeError.noFreezes);
      }

      await txn.insert(
        'streak_freezes',
        <String, Object?>{
          'protected_date': date,
          'used_at': _now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
  }

  Future<int> _currentStock(DatabaseExecutor ex, String? bonusUnlockedAt) async {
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
      initial: FreezeRules.startingFreezes,
      maxStored: FreezeRules.baseMaxFreezes,
      bonusMaxStored: FreezeRules.bonusMaxFreezes,
      bonusUnlockedAt: bonusUnlockedAt,
      events: events,
    );
  }
}
