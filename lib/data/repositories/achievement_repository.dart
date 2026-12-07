import 'package:sqflite/sqflite.dart';

import '../../domain/achievements/achievement_defs.dart';
import '../../domain/stats/stats_helpers.dart';
import 'drawing_repository.dart';
import 'settings_repository.dart';

class AchievementStatus {
  const AchievementStatus({
    required this.def,
    required this.value,
    this.unlockedAt,
  });

  final AchievementDef def;

  /// Where the user stands now (days, drawings, hours, ...).
  final double value;
  final String? unlockedAt;

  bool get unlocked => unlockedAt != null;

  double get progress {
    if (unlocked) return 1;
    if (def.target <= 0) return 1;
    final double r = value / def.target;
    return r < 0 ? 0 : (r > 1 ? 1 : r);
  }
}

/// Achievements. DATA-CORRECTION POLICY: once unlocked, an achievement stays
/// unlocked with its original date, even if drawings are edited or deleted.
class AchievementRepository {
  AchievementRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  Future<AchievementMetrics> loadMetrics() async {
    final Database db = await _dbProvider();

    Future<int> count(String sql) async =>
        Sqflite.firstIntValue(await db.rawQuery(sql)) ?? 0;

    Future<num> number(String sql) async {
      final List<Map<String, Object?>> rows = await db.rawQuery(sql);
      if (rows.isEmpty) return 0;
      final Object? v = rows.first.values.first;
      return v is num ? v : 0;
    }

    final int record =
        await SettingsStore.getInt(db, SettingKeys.longestStreakRecord, 0);
    final int drawings = await count('SELECT COUNT(*) FROM drawings');
    final int activeDays = await count('SELECT COUNT(*) FROM drawing_activities');
    final int challenges = await count(
      'SELECT COUNT(*) FROM weekly_challenges WHERE completed_at IS NOT NULL',
    );
    final int bestMonth = await count(
      'SELECT COALESCE(MAX(c), 0) FROM (SELECT COUNT(*) AS c '
      'FROM drawing_activities GROUP BY substr(activity_date, 1, 7))',
    );

    // Time: finished sessions + minutes typed on drawings without a session.
    final num sessionSeconds = await number(
      "SELECT COALESCE(SUM(duration_seconds), 0) FROM drawing_sessions "
      "WHERE status = 'finished'",
    );
    final num drawingMinutes = await number(
      'SELECT COALESCE(SUM(duration_minutes), 0) FROM drawings '
      'WHERE session_id IS NULL',
    );
    final double hours =
        ((sessionSeconds / 60) + drawingMinutes.toDouble()) / 60;

    // Most drawing days in one Monday-Sunday week.
    final List<Map<String, Object?>> dateRows =
        await db.query('drawing_activities', columns: <String>['activity_date']);
    final Map<String, int> perWeek = <String, int>{};
    for (final Map<String, Object?> r in dateRows) {
      final String week = weekStartKey(r['activity_date'] as String);
      perWeek[week] = (perWeek[week] ?? 0) + 1;
    }
    int bestWeek = 0;
    for (final int c in perWeek.values) {
      if (c > bestWeek) bestWeek = c;
    }

    return AchievementMetrics(
      longestStreak: record,
      totalDrawings: drawings,
      totalHours: hours,
      bestWeekDays: bestWeek,
      bestMonthDays: bestMonth,
      totalActiveDays: activeDays,
      completedChallenges: challenges,
    );
  }

  /// Every achievement with its value and unlock date.
  Future<List<AchievementStatus>> loadStatuses() async {
    final Database db = await _dbProvider();
    final AchievementMetrics metrics = await loadMetrics();
    final Map<String, String> unlocked = await _unlockedMap(db);
    return <AchievementStatus>[
      for (final AchievementDef def in allAchievements)
        AchievementStatus(
          def: def,
          value: achievementValue(def, metrics),
          unlockedAt: unlocked[def.id],
        ),
    ];
  }

  /// Unlocks everything that was reached. Returns ONLY the achievements that
  /// were newly unlocked now. An achievement can never be unlocked twice.
  Future<List<AchievementDef>> evaluateAndUnlock() async {
    final Database db = await _dbProvider();
    final AchievementMetrics metrics = await loadMetrics();
    final List<AchievementDef> fresh = <AchievementDef>[];

    await db.transaction((Transaction txn) async {
      final Map<String, String> unlocked = await _unlockedMap(txn);
      for (final AchievementDef def in allAchievements) {
        if (unlocked.containsKey(def.id)) continue;
        if (!isAchievementReached(def, metrics)) continue;
        await txn.insert(
          'achievements',
          <String, Object?>{
            'achievement_id': def.id,
            'unlocked_at': _now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        fresh.add(def);
      }
    });
    return fresh;
  }

  Future<Map<String, String>> _unlockedMap(DatabaseExecutor ex) async {
    final List<Map<String, Object?>> rows = await ex.query('achievements');
    return <String, String>{
      for (final Map<String, Object?> r in rows)
        r['achievement_id'] as String: r['unlocked_at'] as String,
    };
  }
}
