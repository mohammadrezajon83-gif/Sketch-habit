import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/memories/memory_models.dart';
import '../../domain/models/drawing.dart';
import '../../domain/streak/streak_engine.dart';
import 'drawing_repository.dart';
import 'memories_repository.dart';

class AnnualData {
  const AnnualData({
    required this.year,
    required this.drawings,
    required this.drawingDays,
    required this.hours,
    required this.longestStreak,
    required this.milestones,
    required this.firstDrawing,
    required this.favorites,
    required this.months,
    required this.pairFirst,
    required this.pairLatest,
  });

  final int year;
  final int drawings;
  final int drawingDays;
  final double hours;
  final int longestStreak;
  final List<MilestoneItem> milestones;
  final Drawing? firstDrawing;
  final List<Drawing> favorites;

  /// Months that have drawings, January first.
  final List<MonthRecap> months;
  final Drawing? pairFirst;
  final Drawing? pairLatest;
}

/// The data of "My Art Journey", the yearly summary.
class AnnualRepository {
  AnnualRepository(this._dbProvider, this._memories);

  final DatabaseProvider _dbProvider;
  final MemoriesRepository _memories;

  static const int maxFavorites = 12;

  Future<List<int>> years() async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT DISTINCT substr(activity_date, 1, 4) AS y FROM drawings ORDER BY y DESC',
    );
    return rows.map((Map<String, Object?> r) => int.parse(r['y']! as String)).toList();
  }

  Future<List<Drawing>> yearDrawings(int year) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawings',
      where: 'activity_date BETWEEN ? AND ?',
      whereArgs: <Object?>['$year-01-01', '$year-12-31'],
      orderBy: 'activity_date DESC, created_at DESC, id DESC',
      limit: 400,
    );
    return rows.map((Map<String, Object?> r) => Drawing.fromRow(r)).toList();
  }

  /// The favorites of the year: the ones the user chose, or all drawings
  /// marked as favorite (up to 12).
  Future<List<Drawing>> favorites(int year) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> saved = await db.query(
      'monthly_recaps',
      where: 'month_key = ?',
      whereArgs: <Object?>['$year'],
      limit: 1,
    );
    final String ids = saved.isEmpty ? '' : (saved.first['highlights'] as String? ?? '');
    if (ids.isNotEmpty) {
      final List<String> list = ids.split(',').where((String s) => s.isNotEmpty).toList();
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT * FROM drawings WHERE id IN (${List<String>.filled(list.length, '?').join(',')})',
        list,
      );
      final Map<String, Drawing> byId = <String, Drawing>{
        for (final Map<String, Object?> r in rows) r['id']! as String: Drawing.fromRow(r),
      };
      return <Drawing>[
        for (final String id in list)
          if (byId[id] != null) byId[id]!,
      ];
    }
    final List<Map<String, Object?>> rows = await db.query(
      'drawings',
      where: 'is_favorite = 1 AND activity_date BETWEEN ? AND ?',
      whereArgs: <Object?>['$year-01-01', '$year-12-31'],
      orderBy: 'activity_date ASC, created_at ASC',
      limit: maxFavorites,
    );
    return rows.map((Map<String, Object?> r) => Drawing.fromRow(r)).toList();
  }

  Future<void> saveFavorites(int year, List<String> ids) async {
    final Database db = await _dbProvider();
    await db.insert(
      'monthly_recaps',
      <String, Object?>{
        'month_key': '$year',
        'highlights': ids.take(maxFavorites).join(','),
        'finalized_at': null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<AnnualData> load(int year, {String? today}) async {
    final Database db = await _dbProvider();
    final String from = '$year-01-01';
    final String to = '$year-12-31';
    final String todayDate = today ?? todayKey();

    final List<MonthRecap> months = <MonthRecap>[];
    for (int m = 1; m <= 12; m++) {
      final String key = '$year-${m.toString().padLeft(2, '0')}';
      final MonthRecap recap = await _memories.loadRecap(key, today: todayDate);
      if (recap.totalDrawings > 0) months.add(recap);
    }

    final List<Map<String, Object?>> activeRows = await db.query(
      'drawing_activities',
      columns: <String>['activity_date'],
      where: 'activity_date BETWEEN ? AND ?',
      whereArgs: <Object?>[from, to],
    );
    final Set<String> active =
        activeRows.map((Map<String, Object?> r) => r['activity_date']! as String).toSet();
    final List<Map<String, Object?>> frozen = await db.query(
      'streak_freezes',
      columns: <String>['protected_date'],
      where: 'protected_date BETWEEN ? AND ?',
      whereArgs: <Object?>[from, to],
    );
    final List<Map<String, Object?>> rest = await db.query(
      'weekly_rest_days',
      columns: <String>['rest_date'],
      where: 'rest_date BETWEEN ? AND ?',
      whereArgs: <Object?>[from, to],
    );
    final StreakResult streak = StreakEngine.compute(
      activeDates: active,
      today: todayDate.compareTo(to) < 0 ? todayDate : to,
      frozenDates:
          frozen.map((Map<String, Object?> r) => r['protected_date']! as String).toSet(),
      restDates: rest.map((Map<String, Object?> r) => r['rest_date']! as String).toSet(),
    );

    final List<Map<String, Object?>> milestoneRows = await db.query(
      'achievements',
      where: 'substr(unlocked_at, 1, 4) = ?',
      whereArgs: <Object?>['$year'],
      orderBy: 'unlocked_at ASC',
    );

    Future<Drawing?> edge(String direction) async {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT * FROM drawings WHERE activity_date BETWEEN ? AND ? '
        'ORDER BY activity_date $direction, created_at $direction, id $direction LIMIT 1',
        <Object?>[from, to],
      );
      return rows.isEmpty ? null : Drawing.fromRow(rows.first);
    }

    final Drawing? first = await edge('ASC');
    final Drawing? latest = await edge('DESC');

    int drawings = 0;
    double hours = 0;
    for (final MonthRecap m in months) {
      drawings += m.totalDrawings;
      hours += m.hours;
    }

    return AnnualData(
      year: year,
      drawings: drawings,
      drawingDays: active.length,
      hours: hours,
      longestStreak: streak.longestStreak,
      milestones: <MilestoneItem>[
        for (final Map<String, Object?> r in milestoneRows)
          MilestoneItem(r['achievement_id']! as String, r['unlocked_at']! as String),
      ],
      firstDrawing: first,
      favorites: await favorites(year),
      months: months,
      pairFirst: first,
      pairLatest: (first != null && latest != null && first.id != latest.id) ? latest : null,
    );
  }
}
