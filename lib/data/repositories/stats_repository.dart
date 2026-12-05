import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../domain/stats/stats_helpers.dart';
import 'drawing_repository.dart';

class MonthValue {
  const MonthValue(this.monthKey, this.value);

  /// "2026-12"
  final String monthKey;
  final double value;

  int get month => int.parse(monthKey.substring(5, 7));
}

class WeekValue {
  const WeekValue(this.weekStart, this.value);

  /// The Monday of the week, "2026-11-30".
  final String weekStart;
  final int value;
}

class CategoryCount {
  const CategoryCount(this.category, this.count);

  /// null means: drawings without a category.
  final String? category;
  final int count;
}

class YearValue {
  const YearValue(this.year, this.value);

  final int year;
  final int value;
}

/// Everything the Progress screen shows. All numbers come from stored data.
class StatsSnapshot {
  const StatsSnapshot({
    required this.today,
    required this.totalDrawings,
    required this.totalActiveDays,
    required this.totalSessions,
    required this.totalMinutes,
    required this.averageSessionMinutes,
    required this.activeDaysThisWeek,
    required this.activeDaysThisMonth,
    required this.drawingsByMonth,
    required this.hoursByMonth,
    required this.activeDaysByMonth,
    required this.activeDaysByWeek,
    required this.categories,
    required this.activeDaysByYear,
    required this.drawingsPerDay,
  });

  final String today;
  final int totalDrawings;
  final int totalActiveDays;
  final int totalSessions;
  final double totalMinutes;
  final double averageSessionMinutes;
  final int activeDaysThisWeek;
  final int activeDaysThisMonth;
  final List<MonthValue> drawingsByMonth;
  final List<MonthValue> hoursByMonth;
  final List<MonthValue> activeDaysByMonth;
  final List<WeekValue> activeDaysByWeek;
  final List<CategoryCount> categories;

  /// Newest year first.
  final List<YearValue> activeDaysByYear;

  /// "YYYY-MM-DD" -> number of drawings that day (for the heatmap).
  final Map<String, int> drawingsPerDay;
}

class StatsRepository {
  StatsRepository(this._dbProvider);

  final DatabaseProvider _dbProvider;

  static const int monthsShown = 12;
  static const int weeksShown = 12;

  Future<StatsSnapshot> load({String? today}) async {
    final Database db = await _dbProvider();
    final String todayDate = today ?? todayKey();

    final int totalDrawings = await _count(db, 'SELECT COUNT(*) FROM drawings');
    final int totalActiveDays =
        await _count(db, 'SELECT COUNT(*) FROM drawing_activities');
    final int totalSessions = await _count(
      db,
      "SELECT COUNT(*) FROM drawing_sessions WHERE status = 'finished'",
    );

    // Time: finished sessions, plus the minutes typed on drawings that do
    // NOT belong to a session (so nothing is counted twice).
    final num sessionSeconds = await _number(
      db,
      "SELECT COALESCE(SUM(duration_seconds), 0) FROM drawing_sessions "
      "WHERE status = 'finished'",
    );
    final num drawingMinutes = await _number(
      db,
      'SELECT COALESCE(SUM(duration_minutes), 0) FROM drawings '
      'WHERE session_id IS NULL',
    );
    final double totalMinutes =
        (sessionSeconds / 60) + drawingMinutes.toDouble();

    final int timedSessions = await _count(
      db,
      "SELECT COUNT(*) FROM drawing_sessions "
      "WHERE status = 'finished' AND duration_seconds > 0",
    );
    final int timedDrawings = await _count(
      db,
      'SELECT COUNT(*) FROM drawings '
      'WHERE session_id IS NULL AND duration_minutes > 0',
    );
    final int timedEntries = timedSessions + timedDrawings;
    final double average =
        timedEntries == 0 ? 0.0 : totalMinutes / timedEntries;

    final String weekStart = weekStartKey(todayDate);
    final int activeWeek = await _count(
      db,
      'SELECT COUNT(*) FROM drawing_activities '
      'WHERE activity_date >= ? AND activity_date <= ?',
      <Object?>[weekStart, todayDate],
    );
    final String monthStart = '${monthKeyOf(todayDate)}-01';
    final int activeMonth = await _count(
      db,
      'SELECT COUNT(*) FROM drawing_activities '
      'WHERE activity_date >= ? AND activity_date <= ?',
      <Object?>[monthStart, todayDate],
    );

    // Month charts (last 12 months).
    final List<String> monthKeys = lastMonthKeys(todayDate, monthsShown);
    final List<Object?> rangeArgs = <Object?>['${monthKeys.first}-01'];

    final Map<String, double> drawingsMap = await _monthMap(
      db,
      'SELECT substr(activity_date, 1, 7) AS k, COUNT(*) AS v FROM drawings '
      'WHERE activity_date >= ? GROUP BY k',
      rangeArgs,
    );
    final Map<String, double> drawingMinutesMap = await _monthMap(
      db,
      'SELECT substr(activity_date, 1, 7) AS k, '
      'COALESCE(SUM(duration_minutes), 0) AS v FROM drawings '
      'WHERE session_id IS NULL AND activity_date >= ? GROUP BY k',
      rangeArgs,
    );
    final Map<String, double> sessionMinutesMap = await _monthMap(
      db,
      "SELECT substr(activity_date, 1, 7) AS k, "
      "COALESCE(SUM(duration_seconds), 0) / 60.0 AS v FROM drawing_sessions "
      "WHERE status = 'finished' AND activity_date >= ? GROUP BY k",
      rangeArgs,
    );
    final Map<String, double> activeMap = await _monthMap(
      db,
      'SELECT substr(activity_date, 1, 7) AS k, COUNT(*) AS v '
      'FROM drawing_activities WHERE activity_date >= ? GROUP BY k',
      rangeArgs,
    );

    final List<MonthValue> drawingsByMonth = <MonthValue>[
      for (final String k in monthKeys) MonthValue(k, drawingsMap[k] ?? 0.0),
    ];
    final List<MonthValue> hoursByMonth = <MonthValue>[
      for (final String k in monthKeys)
        MonthValue(
          k,
          ((drawingMinutesMap[k] ?? 0.0) + (sessionMinutesMap[k] ?? 0.0)) / 60,
        ),
    ];
    final List<MonthValue> activeDaysByMonth = <MonthValue>[
      for (final String k in monthKeys) MonthValue(k, activeMap[k] ?? 0.0),
    ];

    // Week chart (last 12 weeks).
    final List<String> weekStarts = lastWeekStarts(todayDate, weeksShown);
    final List<Map<String, Object?>> weekRows = await db.query(
      'drawing_activities',
      columns: <String>['activity_date'],
      where: 'activity_date >= ? AND activity_date <= ?',
      whereArgs: <Object?>[weekStarts.first, todayDate],
    );
    final Map<String, int> weekCounts = <String, int>{};
    for (final Map<String, Object?> row in weekRows) {
      final String start = weekStartKey(row['activity_date'] as String);
      weekCounts[start] = (weekCounts[start] ?? 0) + 1;
    }
    final List<WeekValue> activeDaysByWeek = <WeekValue>[
      for (final String w in weekStarts) WeekValue(w, weekCounts[w] ?? 0),
    ];

    // Categories.
    final List<Map<String, Object?>> categoryRows = await db.rawQuery(
      "SELECT COALESCE(category, '') AS cat, COUNT(*) AS c FROM drawings "
      'GROUP BY cat ORDER BY c DESC, cat ASC',
    );
    final List<CategoryCount> categories = <CategoryCount>[
      for (final Map<String, Object?> r in categoryRows)
        CategoryCount(
          (r['cat'] as String).isEmpty ? null : r['cat'] as String,
          (r['c'] as num).toInt(),
        ),
    ];

    // Years.
    final List<Map<String, Object?>> yearRows = await db.rawQuery(
      'SELECT substr(activity_date, 1, 4) AS y, COUNT(*) AS c '
      'FROM drawing_activities GROUP BY y ORDER BY y DESC',
    );
    final List<YearValue> years = <YearValue>[
      for (final Map<String, Object?> r in yearRows)
        YearValue(int.parse(r['y'] as String), (r['c'] as num).toInt()),
    ];

    // Heatmap data.
    final List<Map<String, Object?>> dayRows = await db.rawQuery(
      'SELECT activity_date, COUNT(*) AS c FROM drawings '
      'GROUP BY activity_date',
    );
    final Map<String, int> perDay = <String, int>{
      for (final Map<String, Object?> r in dayRows)
        r['activity_date'] as String: (r['c'] as num).toInt(),
    };

    return StatsSnapshot(
      today: todayDate,
      totalDrawings: totalDrawings,
      totalActiveDays: totalActiveDays,
      totalSessions: totalSessions,
      totalMinutes: totalMinutes,
      averageSessionMinutes: average,
      activeDaysThisWeek: activeWeek,
      activeDaysThisMonth: activeMonth,
      drawingsByMonth: drawingsByMonth,
      hoursByMonth: hoursByMonth,
      activeDaysByMonth: activeDaysByMonth,
      activeDaysByWeek: activeDaysByWeek,
      categories: categories,
      activeDaysByYear: years,
      drawingsPerDay: perDay,
    );
  }

  Future<int> _count(
    Database db,
    String sql, [
    List<Object?> args = const <Object?>[],
  ]) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(sql, args);
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<num> _number(Database db, String sql) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(sql);
    if (rows.isEmpty) return 0;
    final Object? value = rows.first.values.first;
    return value is num ? value : 0;
  }

  Future<Map<String, double>> _monthMap(
    Database db,
    String sql,
    List<Object?> args,
  ) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(sql, args);
    return <String, double>{
      for (final Map<String, Object?> r in rows)
        r['k'] as String: (r['v'] as num).toDouble(),
    };
  }
}
