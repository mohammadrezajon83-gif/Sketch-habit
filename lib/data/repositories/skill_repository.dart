import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/drawing_options.dart';
import '../../domain/models/drawing.dart';
import '../../domain/skills/skill_stat.dart';
import 'drawing_repository.dart';

class SkillRepository {
  SkillRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  /// One entry for every skill (zeros when never practised).
  Future<List<SkillStat>> loadStats({String? today}) async {
    final Database db = await _dbProvider();
    final String todayDate = today ?? todayKey(_now());
    final String recentFrom = addDaysToKey(todayDate, -29);

    // A drawing's time: its own minutes, or, when it belongs to a timer
    // session, its share of that session.
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
SELECT ds.skill_id AS skill,
  COUNT(DISTINCT d.id) AS drawings,
  COUNT(DISTINCT d.activity_date) AS days,
  MAX(d.activity_date) AS last_date,
  COALESCE(SUM(
    CASE WHEN d.session_id IS NULL THEN d.duration_minutes
    ELSE COALESCE((SELECT s.duration_seconds FROM drawing_sessions s
                   WHERE s.id = d.session_id), 0) / 60.0
         / (SELECT COUNT(*) FROM drawings d2 WHERE d2.session_id = d.session_id)
    END), 0) AS minutes,
  SUM(CASE WHEN d.activity_date >= ? THEN 1 ELSE 0 END) AS recent
FROM drawing_skills ds
JOIN drawings d ON d.id = ds.drawing_id
GROUP BY ds.skill_id
''',
      <Object?>[recentFrom],
    );

    final Map<String, Map<String, Object?>> bySkill = <String, Map<String, Object?>>{
      for (final Map<String, Object?> r in rows) r['skill'] as String: r,
    };

    final List<Map<String, Object?>> confidenceRows = await db.query(
      'user_skills',
      columns: <String>['skill_id', 'confidence'],
    );
    final Map<String, int?> confidence = <String, int?>{
      for (final Map<String, Object?> r in confidenceRows)
        r['skill_id'] as String: r['confidence'] as int?,
    };

    return <SkillStat>[
      for (final String id in skillIds)
        SkillStat(
          skillId: id,
          drawings: ((bySkill[id]?['drawings']) as num?)?.toInt() ?? 0,
          activeDays: ((bySkill[id]?['days']) as num?)?.toInt() ?? 0,
          minutes: ((bySkill[id]?['minutes']) as num?)?.toDouble() ?? 0.0,
          lastDate: bySkill[id]?['last_date'] as String?,
          recentDrawings: ((bySkill[id]?['recent']) as num?)?.toInt() ?? 0,
          confidence: confidence[id],
        ),
    ];
  }

  /// Sets the user's own rating (1 to 5). null clears it.
  Future<void> setConfidence(String skillId, int? value) async {
    if (value != null && (value < 1 || value > 5)) {
      throw ArgumentError('Confidence must be between 1 and 5.');
    }
    final Database db = await _dbProvider();
    await db.insert(
      'user_skills',
      <String, Object?>{
        'skill_id': skillId,
        'confidence': value,
        'updated_at': _now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Drawing>> getRecentDrawings(String skillId, {int limit = 30}) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT d.* FROM drawings d '
      'JOIN drawing_skills ds ON ds.drawing_id = d.id '
      'WHERE ds.skill_id = ? '
      'ORDER BY d.activity_date DESC, d.created_at DESC, d.id DESC LIMIT ?',
      <Object?>[skillId, limit],
    );
    return rows.map((Map<String, Object?> r) => Drawing.fromRow(r)).toList();
  }
}
