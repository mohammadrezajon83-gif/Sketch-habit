import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/id_utils.dart';
import '../../domain/mood/mood.dart';
import 'drawing_repository.dart';

/// Mood and energy notes. Private, stored only on this phone, and meant for
/// personal reflection only.
class MoodRepository {
  MoodRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  /// A note that is not tied to a session.
  Future<void> add({String? mood, int? energy, String? date}) async {
    if (mood == null && energy == null) return;
    _checkEnergy(energy);
    final Database db = await _dbProvider();
    await db.insert('mood_entries', _row(mood, energy, date, null));
  }

  /// The note of one session (a session has at most one). Choosing nothing
  /// removes it.
  Future<void> saveForSession({
    required String sessionId,
    required String activityDate,
    String? mood,
    int? energy,
  }) async {
    _checkEnergy(energy);
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      await txn.delete(
        'mood_entries',
        where: 'session_id = ?',
        whereArgs: <Object?>[sessionId],
      );
      if (mood == null && energy == null) return;
      await txn.insert('mood_entries', _row(mood, energy, activityDate, sessionId));
    });
  }

  Future<MoodInsights> insights() async {
    final Database db = await _dbProvider();

    final int total = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM mood_entries'),
        ) ??
        0;

    final List<Map<String, Object?>> countRows = await db.rawQuery(
      'SELECT mood, COUNT(*) AS c FROM mood_entries '
      "WHERE mood != '$moodUnspecified' GROUP BY mood ORDER BY c DESC, mood ASC",
    );
    final List<Map<String, Object?>> averageRows = await db.rawQuery(
      'SELECT m.mood AS mood, AVG(s.duration_seconds) / 60.0 AS minutes '
      'FROM mood_entries m JOIN drawing_sessions s ON s.id = m.session_id '
      "WHERE s.status = 'finished' AND m.mood != '$moodUnspecified' "
      'GROUP BY m.mood ORDER BY m.mood ASC',
    );
    final List<Map<String, Object?>> energyRows = await db.rawQuery(
      'SELECT m.energy AS level, COUNT(*) AS entries, '
      'AVG((SELECT COUNT(*) FROM drawings d '
      'WHERE d.activity_date = m.activity_date)) AS avg_drawings '
      'FROM mood_entries m WHERE m.energy IS NOT NULL GROUP BY m.energy',
    );

    final Map<int, Map<String, Object?>> byLevel = <int, Map<String, Object?>>{
      for (final Map<String, Object?> r in energyRows) (r['level'] as num).toInt(): r,
    };

    return MoodInsights(
      totalEntries: total,
      moodCounts: <MoodCount>[
        for (final Map<String, Object?> r in countRows)
          MoodCount(r['mood'] as String, (r['c'] as num).toInt()),
      ],
      averageSessionByMood: <MoodAverage>[
        for (final Map<String, Object?> r in averageRows)
          MoodAverage(r['mood'] as String, (r['minutes'] as num).toDouble()),
      ],
      energy: <EnergyStat>[
        for (int level = 1; level <= 5; level++)
          EnergyStat(
            level,
            (byLevel[level]?['entries'] as num?)?.toInt() ?? 0,
            (byLevel[level]?['avg_drawings'] as num?)?.toDouble() ?? 0.0,
          ),
      ],
    );
  }

  Map<String, Object?> _row(String? mood, int? energy, String? date, String? sessionId) {
    return <String, Object?>{
      'id': generateId(),
      'activity_date': date ?? todayKey(_now()),
      'session_id': sessionId,
      'mood': mood ?? moodUnspecified,
      'energy': energy,
      'created_at': _now().toIso8601String(),
    };
  }

  void _checkEnergy(int? energy) {
    if (energy != null && (energy < 1 || energy > 5)) {
      throw ArgumentError('Energy must be between 1 and 5.');
    }
  }
}
