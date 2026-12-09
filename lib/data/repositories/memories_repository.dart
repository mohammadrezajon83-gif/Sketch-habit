import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/id_utils.dart';
import '../../domain/memories/memory_models.dart';
import '../../domain/models/drawing.dart';
import '../../domain/streak/streak_engine.dart';
import 'drawing_repository.dart';

/// Before/after, On This Day, monthly recaps and the art timeline.
/// Everything is read from the stored data and works offline.
class MemoriesRepository {
  MemoriesRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  Drawing _drawing(Map<String, Object?> row) => Drawing.fromRow(row);

  // ------------------------------------------------------------ compare

  /// The oldest and the newest drawing, optionally of one category or skill.
  Future<DrawingPair> firstAndLatest({String? category, String? skill}) async {
    final Database db = await _dbProvider();
    final List<String> where = <String>[];
    final List<Object?> args = <Object?>[];
    String from = 'drawings d';
    if (category != null) {
      where.add('d.category = ?');
      args.add(category);
    }
    if (skill != null) {
      from = 'drawings d JOIN drawing_skills ds ON ds.drawing_id = d.id';
      where.add('ds.skill_id = ?');
      args.add(skill);
    }
    final String whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';

    Future<Drawing?> one(String direction) async {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT d.* FROM $from $whereSql '
        'ORDER BY d.activity_date $direction, d.created_at $direction, '
        'd.id $direction LIMIT 1',
        args,
      );
      return rows.isEmpty ? null : _drawing(rows.first);
    }

    final Drawing? first = await one('ASC');
    final Drawing? latest = await one('DESC');
    if (first != null && latest != null && first.id == latest.id) {
      return DrawingPair(first, null);
    }
    return DrawingPair(first, latest);
  }

  Future<Drawing?> latestDrawing() async => (await firstAndLatest()).latest ??
      (await firstAndLatest()).first;

  Future<List<Drawing>> newestDrawings({int limit = 300}) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawings',
      orderBy: 'activity_date DESC, created_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(_drawing).toList();
  }

  // --------------------------------------------------------- on this day

  /// Drawings made on the same day of the month, 1, 2, 3... months ago.
  Future<List<OnThisDayItem>> onThisDay(String today, {int maxMonths = 240}) async {
    final Database db = await _dbProvider();
    final Map<String, int> back = <String, int>{
      for (int m = 1; m <= maxMonths; m++) sameDayMonthsBack(today, m): m,
    };
    final List<String> dates = back.keys.toList();
    final String marks = List<String>.filled(dates.length, '?').join(',');
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT * FROM drawings WHERE activity_date IN ($marks) '
      'ORDER BY created_at DESC',
      dates,
    );
    final List<OnThisDayItem> items = <OnThisDayItem>[
      for (final Map<String, Object?> r in rows)
        OnThisDayItem(_drawing(r), back[r['activity_date'] as String] ?? 0),
    ];
    items.sort((OnThisDayItem a, OnThisDayItem b) => a.monthsBack.compareTo(b.monthsBack));
    return items;
  }

  // ------------------------------------------------------------- recaps

  /// Months that have drawings, newest first, with their review state.
  Future<List<RecapSummary>> recapMonths() async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT substr(activity_date, 1, 7) AS m, COUNT(*) AS c FROM drawings '
      'GROUP BY m ORDER BY m DESC',
    );
    final List<Map<String, Object?>> states = await db.query(
      'monthly_recaps',
      columns: <String>['month_key', 'finalized_at'],
    );
    final Map<String, bool> finalized = <String, bool>{
      for (final Map<String, Object?> s in states)
        s['month_key'] as String: s['finalized_at'] != null,
    };
    return <RecapSummary>[
      for (final Map<String, Object?> r in rows)
        RecapSummary(
          r['m'] as String,
          (r['c'] as num).toInt(),
          finalized[r['m'] as String] ?? false,
        ),
    ];
  }

  Future<MonthRecap> loadRecap(String monthKey, {String? today}) async {
    final Database db = await _dbProvider();
    final String todayDate = today ?? todayKey(_now());
    final String from = firstDayOfMonth(monthKey);
    final String to = lastDayOfMonth(monthKey);
    final List<Object?> range = <Object?>[from, to];

    Future<int> count(String sql, List<Object?> args) async =>
        Sqflite.firstIntValue(await db.rawQuery(sql, args)) ?? 0;

    final int total = await count(
      'SELECT COUNT(*) FROM drawings WHERE activity_date BETWEEN ? AND ?',
      range,
    );

    final List<Map<String, Object?>> activeRows = await db.query(
      'drawing_activities',
      columns: <String>['activity_date'],
      where: 'activity_date BETWEEN ? AND ?',
      whereArgs: range,
    );
    final Set<String> activeDates = activeRows
        .map((Map<String, Object?> r) => r['activity_date'] as String)
        .toSet();
    final List<Map<String, Object?>> frozenRows = await db.query(
      'streak_freezes',
      columns: <String>['protected_date'],
      where: 'protected_date BETWEEN ? AND ?',
      whereArgs: range,
    );
    final List<Map<String, Object?>> restRows = await db.query(
      'weekly_rest_days',
      columns: <String>['rest_date'],
      where: 'rest_date BETWEEN ? AND ?',
      whereArgs: range,
    );
    final StreakResult streak = StreakEngine.compute(
      activeDates: activeDates,
      today: todayDate.compareTo(to) < 0 ? todayDate : to,
      frozenDates: frozenRows
          .map((Map<String, Object?> r) => r['protected_date'] as String)
          .toSet(),
      restDates: restRows
          .map((Map<String, Object?> r) => r['rest_date'] as String)
          .toSet(),
    );

    final List<Map<String, Object?>> sessionRows = await db.rawQuery(
      "SELECT COALESCE(SUM(duration_seconds), 0) FROM drawing_sessions "
      "WHERE status = 'finished' AND activity_date BETWEEN ? AND ?",
      range,
    );
    final List<Map<String, Object?>> minuteRows = await db.rawQuery(
      'SELECT COALESCE(SUM(duration_minutes), 0) FROM drawings '
      'WHERE session_id IS NULL AND activity_date BETWEEN ? AND ?',
      range,
    );
    final num seconds = (sessionRows.first.values.first as num?) ?? 0;
    final num minutes = (minuteRows.first.values.first as num?) ?? 0;
    final double hours = ((seconds / 60) + minutes.toDouble()) / 60;

    final List<Map<String, Object?>> categoryRows = await db.rawQuery(
      'SELECT category, COUNT(*) AS c FROM drawings '
      'WHERE category IS NOT NULL AND activity_date BETWEEN ? AND ? '
      'GROUP BY category ORDER BY c DESC, category ASC LIMIT 3',
      range,
    );

    final List<Map<String, Object?>> favoriteRows = await db.query(
      'drawings',
      where: 'is_favorite = 1 AND activity_date BETWEEN ? AND ?',
      whereArgs: range,
      orderBy: 'activity_date ASC, created_at ASC',
    );
    final List<Drawing> favorites = favoriteRows.map(_drawing).toList();

    final List<Map<String, Object?>> milestoneRows = await db.query(
      'achievements',
      where: 'substr(unlocked_at, 1, 7) = ?',
      whereArgs: <Object?>[monthKey],
      orderBy: 'unlocked_at ASC',
    );
    final int challenges = await count(
      'SELECT COUNT(*) FROM weekly_challenges WHERE substr(completed_at, 1, 7) = ?',
      <Object?>[monthKey],
    );

    // The user's chosen highlights, or a suggestion.
    final List<Map<String, Object?>> stateRows = await db.query(
      'monthly_recaps',
      where: 'month_key = ?',
      whereArgs: <Object?>[monthKey],
      limit: 1,
    );
    final String saved =
        stateRows.isEmpty ? '' : (stateRows.first['highlights'] as String? ?? '');
    final String? finalizedAt =
        stateRows.isEmpty ? null : stateRows.first['finalized_at'] as String?;

    List<Drawing> highlights;
    final bool chosen = saved.isNotEmpty;
    if (chosen) {
      highlights = await _byIds(db, saved.split(','));
    } else {
      highlights = await _suggestHighlights(db, from, to, favorites);
    }

    return MonthRecap(
      monthKey: monthKey,
      totalDrawings: total,
      activeDays: activeDates.length,
      hours: hours,
      longestStreak: streak.longestStreak,
      topCategories: <CategoryTotal>[
        for (final Map<String, Object?> r in categoryRows)
          CategoryTotal(r['category'] as String, (r['c'] as num).toInt()),
      ],
      favorites: favorites,
      milestones: <MilestoneItem>[
        for (final Map<String, Object?> r in milestoneRows)
          MilestoneItem(r['achievement_id'] as String, r['unlocked_at'] as String),
      ],
      challengesCompleted: challenges,
      highlights: highlights,
      highlightsChosen: chosen,
      finalizedAt: finalizedAt,
    );
  }

  /// Saves the user's highlights (up to [maxHighlights]). A final recap has
  /// to be reopened first, so nothing changes by accident.
  Future<void> saveHighlights(String monthKey, List<String> ids) async {
    final Database db = await _dbProvider();
    final List<String> clean = ids.take(maxHighlights).toList();
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'monthly_recaps',
        where: 'month_key = ?',
        whereArgs: <Object?>[monthKey],
        limit: 1,
      );
      if (rows.isNotEmpty && rows.first['finalized_at'] != null) {
        throw StateError('Reopen this recap before changing it.');
      }
      await txn.insert(
        'monthly_recaps',
        <String, Object?>{
          'month_key': monthKey,
          'highlights': clean.join(','),
          'finalized_at': null,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  /// Marks the recap as reviewed and final.
  Future<void> finalizeRecap(String monthKey) async {
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      await txn.insert(
        'monthly_recaps',
        <String, Object?>{'month_key': monthKey, 'highlights': ''},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      await txn.update(
        'monthly_recaps',
        <String, Object?>{'finalized_at': _now().toIso8601String()},
        where: 'month_key = ?',
        whereArgs: <Object?>[monthKey],
      );
    });
  }

  Future<void> reopenRecap(String monthKey) async {
    final Database db = await _dbProvider();
    await db.update(
      'monthly_recaps',
      <String, Object?>{'finalized_at': null},
      where: 'month_key = ?',
      whereArgs: <Object?>[monthKey],
    );
  }

  static const int maxHighlights = 6;

  Future<List<Drawing>> monthDrawings(String monthKey) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawings',
      where: 'activity_date BETWEEN ? AND ?',
      whereArgs: <Object?>[firstDayOfMonth(monthKey), lastDayOfMonth(monthKey)],
      orderBy: 'activity_date DESC, created_at DESC, id DESC',
      limit: 300,
    );
    return rows.map(_drawing).toList();
  }

  Future<List<Drawing>> _byIds(DatabaseExecutor ex, List<String> ids) async {
    final List<String> clean = ids.where((String s) => s.isNotEmpty).toList();
    if (clean.isEmpty) return <Drawing>[];
    final String marks = List<String>.filled(clean.length, '?').join(',');
    final List<Map<String, Object?>> rows = await ex.rawQuery(
      'SELECT * FROM drawings WHERE id IN ($marks)',
      clean,
    );
    final Map<String, Drawing> byId = <String, Drawing>{
      for (final Map<String, Object?> r in rows) r['id'] as String: _drawing(r),
    };
    // Keep the user's order; drawings that were deleted are dropped.
    return <Drawing>[
      for (final String id in clean)
        if (byId[id] != null) byId[id]!,
    ];
  }

  /// Favorites first, then the newest drawings of the month.
  Future<List<Drawing>> _suggestHighlights(
    DatabaseExecutor ex,
    String from,
    String to,
    List<Drawing> favorites,
  ) async {
    final List<Drawing> result = favorites.take(maxHighlights).toList();
    if (result.length >= maxHighlights) return result;
    final List<Map<String, Object?>> rows = await ex.query(
      'drawings',
      where: 'is_favorite = 0 AND activity_date BETWEEN ? AND ?',
      whereArgs: <Object?>[from, to],
      orderBy: 'activity_date DESC, created_at DESC, id DESC',
      limit: maxHighlights - result.length,
    );
    result.addAll(rows.map(_drawing));
    return result;
  }

  // ----------------------------------------------------------- timeline

  /// Months that have something to show, newest first.
  Future<List<String>> timelineMonths() async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT m FROM ('
      'SELECT substr(activity_date, 1, 7) AS m FROM drawings '
      'UNION SELECT substr(unlocked_at, 1, 7) FROM achievements '
      'UNION SELECT substr(event_date, 1, 7) FROM art_events'
      ') GROUP BY m ORDER BY m DESC',
    );
    return rows.map((Map<String, Object?> r) => r['m'] as String).toList();
  }

  Future<TimelineMonth> loadTimelineMonth(String monthKey) async {
    final Database db = await _dbProvider();
    final List<Object?> range = <Object?>[
      firstDayOfMonth(monthKey),
      lastDayOfMonth(monthKey),
    ];
    final List<Map<String, Object?>> drawingRows = await db.query(
      'drawings',
      where: 'activity_date BETWEEN ? AND ?',
      whereArgs: range,
      orderBy: 'activity_date DESC, created_at DESC, id DESC',
      limit: 300,
    );
    final int days = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM drawing_activities '
            'WHERE activity_date BETWEEN ? AND ?',
            range,
          ),
        ) ??
        0;
    final List<Map<String, Object?>> milestoneRows = await db.query(
      'achievements',
      where: 'substr(unlocked_at, 1, 7) = ?',
      whereArgs: <Object?>[monthKey],
      orderBy: 'unlocked_at ASC',
    );
    return TimelineMonth(
      monthKey: monthKey,
      drawings: drawingRows.map(_drawing).toList(),
      activeDays: days,
      milestones: <MilestoneItem>[
        for (final Map<String, Object?> r in milestoneRows)
          MilestoneItem(r['achievement_id'] as String, r['unlocked_at'] as String),
      ],
      events: await eventsOfMonth(monthKey),
    );
  }

  // ------------------------------------------------------ personal events

  Future<List<ArtEvent>> eventsOfMonth(String monthKey) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'art_events',
      where: 'substr(event_date, 1, 7) = ?',
      whereArgs: <Object?>[monthKey],
      orderBy: 'event_date DESC, created_at DESC',
    );
    return rows
        .map(
          (Map<String, Object?> r) => ArtEvent(
            id: r['id'] as String,
            date: r['event_date'] as String,
            title: r['title'] as String,
            notes: (r['notes'] as String?) ?? '',
          ),
        )
        .toList();
  }

  Future<void> addEvent({
    required String date,
    required String title,
    String notes = '',
  }) async {
    final String cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError('An event needs a title.');
    if (!isValidDateKey(date)) throw ArgumentError('That date is not valid.');
    final Database db = await _dbProvider();
    await db.insert('art_events', <String, Object?>{
      'id': generateId(),
      'event_date': date,
      'title': cleanTitle,
      'notes': notes.trim(),
      'created_at': _now().toIso8601String(),
    });
  }

  Future<void> updateEvent(
    String id, {
    required String date,
    required String title,
    required String notes,
  }) async {
    final String cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError('An event needs a title.');
    if (!isValidDateKey(date)) throw ArgumentError('That date is not valid.');
    final Database db = await _dbProvider();
    await db.update(
      'art_events',
      <String, Object?>{
        'event_date': date,
        'title': cleanTitle,
        'notes': notes.trim(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> deleteEvent(String id) async {
    final Database db = await _dbProvider();
    await db.delete('art_events', where: 'id = ?', whereArgs: <Object?>[id]);
  }
}
