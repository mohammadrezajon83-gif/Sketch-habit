import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/stats_repository.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// 2026-12-05 is a Saturday. This week runs 2026-11-30 .. 2026-12-06.
const String today = '2026-12-05';

Future<Database> openTestDb() {
  return databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: latestSchemaVersion,
      singleInstance: false,
      onConfigure: AppDatabase.configure,
      onCreate: AppDatabase.create,
      onUpgrade: AppDatabase.upgrade,
    ),
  );
}

Drawing make(
  String id,
  String date, {
  int minutes = 0,
  String? category,
}) {
  return Drawing(
    id: id,
    title: '',
    imagePath: 'images/$id.jpg',
    thumbnailPath: null,
    isCompressed: false,
    createdAt: '${date}T10:00:00',
    activityDate: date,
    durationMinutes: minutes,
    category: category,
    notes: '',
    isFavorite: false,
  );
}

void main() {
  sqfliteFfiInit();

  late Database db;
  late DrawingRepository drawings;
  late StatsRepository stats;

  setUp(() async {
    db = await openTestDb();
    drawings = DrawingRepository(() async => db);
    stats = StatsRepository(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('an empty sketchbook gives zeros, not errors', () async {
    final StatsSnapshot s = await stats.load(today: today);
    expect(s.totalDrawings, 0);
    expect(s.totalActiveDays, 0);
    expect(s.totalSessions, 0);
    expect(s.totalMinutes, 0);
    expect(s.averageSessionMinutes, 0);
    expect(s.activeDaysThisWeek, 0);
    expect(s.activeDaysThisMonth, 0);
    expect(s.drawingsByMonth.length, 12);
    expect(s.drawingsByMonth.every((m) => m.value == 0), isTrue);
    expect(s.activeDaysByWeek.length, 12);
    expect(s.categories, isEmpty);
    expect(s.activeDaysByYear, isEmpty);
    expect(s.drawingsPerDay, isEmpty);
  });

  group('with data', () {
    setUp(() async {
      await drawings.insertDrawing(
        make('a', '2026-12-05', minutes: 30, category: 'portrait'),
      );
      await drawings.insertDrawing(
        make('b', '2026-12-05', minutes: 15, category: 'portrait'),
      );
      await drawings.insertDrawing(
        make('c', '2026-12-03', minutes: 45, category: 'animals'),
      );
      await drawings.insertDrawing(make('d', '2026-12-01'));
      await drawings.insertDrawing(make('e', '2026-11-29', minutes: 60));
      await drawings.insertDrawing(make('f', '2026-11-30'));

      // A finished 30 minute session, with one drawing that belongs to it.
      // The drawing's own 30 minutes must NOT be counted twice.
      await db.insert('drawing_sessions', <String, Object?>{
        'id': 's1',
        'activity_date': '2026-12-02',
        'started_at': '2026-12-02T09:00:00',
        'status': 'finished',
        'duration_seconds': 1800,
      });
      await drawings.insertDrawing(make('g', '2026-12-02', minutes: 30));
      await db.update(
        'drawings',
        <String, Object?>{'session_id': 's1'},
        where: 'id = ?',
        whereArgs: <Object?>['g'],
      );
    });

    test('totals', () async {
      final StatsSnapshot s = await stats.load(today: today);
      expect(s.totalDrawings, 7);
      expect(s.totalActiveDays, 6);
      expect(s.totalSessions, 1);
    });

    test('time is counted once: sessions plus drawings without a session', () async {
      final StatsSnapshot s = await stats.load(today: today);
      // 30 + 15 + 45 + 60 minutes on drawings + 30 minutes session
      expect(s.totalMinutes, closeTo(180, 0.001));
      // 5 timed entries (4 drawings + 1 session)
      expect(s.averageSessionMinutes, closeTo(36, 0.001));
    });

    test('active days this week and this month', () async {
      final StatsSnapshot s = await stats.load(today: today);
      // 11-30, 12-01, 12-02, 12-03, 12-05
      expect(s.activeDaysThisWeek, 5);
      // 12-01, 12-02, 12-03, 12-05
      expect(s.activeDaysThisMonth, 4);
    });

    test('monthly charts cover the last 12 months', () async {
      final StatsSnapshot s = await stats.load(today: today);
      expect(s.drawingsByMonth.length, 12);
      expect(s.drawingsByMonth.last.monthKey, '2026-12');
      expect(s.drawingsByMonth.last.value, 5);
      expect(s.drawingsByMonth[10].monthKey, '2026-11');
      expect(s.drawingsByMonth[10].value, 2);

      // December: 30 + 15 + 45 minutes + 30 minutes session = 120 minutes
      expect(s.hoursByMonth.last.value, closeTo(2.0, 0.001));
      // November: 60 minutes
      expect(s.hoursByMonth[10].value, closeTo(1.0, 0.001));

      expect(s.activeDaysByMonth.last.value, 4);
      expect(s.activeDaysByMonth[10].value, 2);
    });

    test('weekly chart starts weeks on Monday', () async {
      final StatsSnapshot s = await stats.load(today: today);
      expect(s.activeDaysByWeek.length, 12);
      expect(s.activeDaysByWeek.last.weekStart, '2026-11-30');
      expect(s.activeDaysByWeek.last.value, 5);
      // 11-29 is a Sunday: it belongs to the week that starts on 11-23.
      expect(s.activeDaysByWeek[10].weekStart, '2026-11-23');
      expect(s.activeDaysByWeek[10].value, 1);
    });

    test('categories include drawings without a category', () async {
      final StatsSnapshot s = await stats.load(today: today);
      expect(s.categories.length, 3);
      expect(s.categories[0].category, isNull);
      expect(s.categories[0].count, 4);
      expect(s.categories[1].category, 'portrait');
      expect(s.categories[1].count, 2);
      expect(s.categories[2].category, 'animals');
      expect(s.categories[2].count, 1);
    });

    test('years and heatmap data', () async {
      final StatsSnapshot s = await stats.load(today: today);
      expect(s.activeDaysByYear.length, 1);
      expect(s.activeDaysByYear.first.year, 2026);
      expect(s.activeDaysByYear.first.value, 6);
      expect(s.drawingsPerDay['2026-12-05'], 2);
      expect(s.drawingsPerDay['2026-12-01'], 1);
      expect(s.drawingsPerDay['2026-12-04'], isNull);
    });

    test('numbers follow the data after a delete', () async {
      await drawings.deleteDrawing('a');
      final StatsSnapshot s = await stats.load(today: today);
      expect(s.totalDrawings, 6);
      expect(s.drawingsPerDay['2026-12-05'], 1);
      expect(s.totalMinutes, closeTo(150, 0.001));
    });
  });

  test('sessions that are not finished are ignored', () async {
    await db.insert('drawing_sessions', <String, Object?>{
      'id': 'running',
      'activity_date': '2026-12-05',
      'started_at': '2026-12-05T09:00:00',
      'status': 'running',
      'duration_seconds': 600,
    });
    final StatsSnapshot s = await stats.load(today: today);
    expect(s.totalSessions, 0);
    expect(s.totalMinutes, 0);
  });
}
