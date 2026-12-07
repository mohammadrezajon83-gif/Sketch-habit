import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/challenges/challenge_templates.dart';
import '../../domain/stats/stats_helpers.dart';
import 'drawing_repository.dart';

/// Weekly challenges: optional, and never punishing. A challenge you do not
/// finish simply ends with the week. Nothing is counted against you.
class ChallengeRepository {
  ChallengeRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  String _idFor(String key, String weekStart) => '$key:$weekStart';

  /// Makes sure this week's challenges exist.
  Future<void> ensureWeek(String today) async {
    final String weekStart = weekStartKey(today);
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      for (final ChallengeTemplate t in challengesForWeek(weekStart)) {
        await txn.insert(
          'weekly_challenges',
          <String, Object?>{
            'id': _idFor(t.key, weekStart),
            'challenge_key': t.key,
            'week_start': weekStart,
            'target': t.target,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  /// This week's challenges with their live progress.
  Future<List<WeeklyChallenge>> loadWeek(String today) async {
    await ensureWeek(today);
    final String weekStart = weekStartKey(today);
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'weekly_challenges',
      where: 'week_start = ?',
      whereArgs: <Object?>[weekStart],
      orderBy: 'rowid ASC',
    );
    final List<WeeklyChallenge> result = <WeeklyChallenge>[];
    for (final Map<String, Object?> r in rows) {
      final ChallengeTemplate? template =
          challengeTemplateByKey(r['challenge_key'] as String);
      if (template == null) continue;
      result.add(
        WeeklyChallenge(
          id: r['id'] as String,
          template: template,
          weekStart: weekStart,
          target: r['target'] as int,
          progress: await measure(template, weekStart),
          completedAt: r['completed_at'] as String?,
        ),
      );
    }
    return result;
  }

  /// Marks the challenges that were reached. Returns the newly completed
  /// ones. A completed challenge stays completed.
  Future<List<WeeklyChallenge>> evaluate(String today) async {
    final List<WeeklyChallenge> week = await loadWeek(today);
    final Database db = await _dbProvider();
    final List<WeeklyChallenge> done = <WeeklyChallenge>[];
    for (final WeeklyChallenge c in week) {
      if (c.isCompleted || c.progress < c.target) continue;
      final int rows = await db.update(
        'weekly_challenges',
        <String, Object?>{'completed_at': _now().toIso8601String()},
        where: 'id = ? AND completed_at IS NULL',
        whereArgs: <Object?>[c.id],
      );
      if (rows > 0) done.add(c);
    }
    return done;
  }

  Future<int> completedCount() async {
    final Database db = await _dbProvider();
    return Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM weekly_challenges WHERE completed_at IS NOT NULL',
          ),
        ) ??
        0;
  }

  /// How far a challenge is, counted from the real data of that week.
  Future<int> measure(ChallengeTemplate t, String weekStart) async {
    final Database db = await _dbProvider();
    final String from = weekStart;
    final String to = addDaysToKey(weekStart, 6);
    final List<Object?> range = <Object?>[from, to];

    Future<int> count(String sql, List<Object?> args) async =>
        Sqflite.firstIntValue(await db.rawQuery(sql, args)) ?? 0;

    switch (t.type) {
      case 'sessions':
        return count(
          "SELECT COUNT(*) FROM drawing_sessions WHERE status = 'finished' "
          'AND activity_date BETWEEN ? AND ?',
          range,
        );
      case 'category_drawings':
        return count(
          'SELECT COUNT(*) FROM drawings WHERE category = ? '
          'AND activity_date BETWEEN ? AND ?',
          <Object?>[t.arg, from, to],
        );
      case 'skill_days':
        return count(
          'SELECT COUNT(DISTINCT d.activity_date) FROM drawings d '
          'WHERE d.activity_date BETWEEN ? AND ? '
          'AND (d.category = ? OR EXISTS (SELECT 1 FROM drawing_skills s '
          'WHERE s.drawing_id = d.id AND s.skill_id = ?))',
          <Object?>[from, to, t.arg, t.arg],
        );
      case 'minutes':
        final List<Map<String, Object?>> s = await db.rawQuery(
          "SELECT COALESCE(SUM(duration_seconds), 0) FROM drawing_sessions "
          "WHERE status = 'finished' AND activity_date BETWEEN ? AND ?",
          range,
        );
        final List<Map<String, Object?>> d = await db.rawQuery(
          'SELECT COALESCE(SUM(duration_minutes), 0) FROM drawings '
          'WHERE session_id IS NULL AND activity_date BETWEEN ? AND ?',
          range,
        );
        final num seconds = (s.first.values.first as num?) ?? 0;
        final num minutes = (d.first.values.first as num?) ?? 0;
        return ((seconds / 60) + minutes.toDouble()).floor();
      case 'drawings':
        return count(
          'SELECT COUNT(*) FROM drawings WHERE activity_date BETWEEN ? AND ?',
          range,
        );
      case 'active_days':
        return count(
          'SELECT COUNT(*) FROM drawing_activities '
          'WHERE activity_date BETWEEN ? AND ?',
          range,
        );
    }
    return 0;
  }
}
