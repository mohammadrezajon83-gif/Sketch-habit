import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/mood_repository.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sketch_habit/domain/mood/mood.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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


Drawing make(String id, String date) {
  return Drawing(
    id: id,
    title: '',
    imagePath: 'images/$id.jpg',
    thumbnailPath: null,
    isCompressed: false,
    createdAt: '${date}T10:00:00',
    activityDate: date,
    durationMinutes: 0,
    category: null,
    notes: '',
    isFavorite: false,
  );
}

void main() {
  sqfliteFfiInit();

  late Database db;
  late MoodRepository moods;
  late DrawingRepository drawings;

  setUp(() async {
    db = await openTestDb();
    moods = MoodRepository(() async => db);
    drawings = DrawingRepository(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> session(String id, int seconds, {String date = '2026-12-05'}) async {
    await db.insert('drawing_sessions', <String, Object?>{
      'id': id,
      'activity_date': date,
      'started_at': '${date}T09:00:00',
      'status': 'finished',
      'duration_seconds': seconds,
    });
  }

  test('no entries gives empty insights', () async {
    final MoodInsights i = await moods.insights();
    expect(i.totalEntries, 0);
    expect(i.mostCommon, isNull);
    expect(i.energy.length, 5);
    expect(i.energy.every((e) => e.entries == 0 && e.averageDrawings == 0), isTrue);
  });

  test('the most common mood', () async {
    await moods.add(mood: 'calm', date: '2026-12-01');
    await moods.add(mood: 'calm', date: '2026-12-02');
    await moods.add(mood: 'focused', date: '2026-12-03');
    final MoodInsights i = await moods.insights();
    expect(i.totalEntries, 3);
    expect(i.mostCommon!.mood, 'calm');
    expect(i.mostCommon!.count, 2);
    expect(i.moodCounts.map((c) => c.mood).toList(), <String>['calm', 'focused']);
  });

  test('an energy level alone is kept, but is not a mood', () async {
    await moods.add(energy: 4, date: '2026-12-01');
    final MoodInsights i = await moods.insights();
    expect(i.totalEntries, 1);
    expect(i.moodCounts, isEmpty);
    expect(i.energy[3].entries, 1);
  });

  test('nothing chosen saves nothing', () async {
    await moods.add();
    expect((await db.query('mood_entries')).length, 0);
  });

  test('average session length by mood', () async {
    await session('s1', 1800);
    await session('s2', 3600);
    await session('s3', 600);
    await moods.saveForSession(
        sessionId: 's1', activityDate: '2026-12-05', mood: 'focused');
    await moods.saveForSession(
        sessionId: 's2', activityDate: '2026-12-05', mood: 'focused');
    await moods.saveForSession(
        sessionId: 's3', activityDate: '2026-12-05', mood: 'tired');
    final MoodInsights i = await moods.insights();
    final Map<String, double> avg = <String, double>{
      for (final a in i.averageSessionByMood) a.mood: a.averageMinutes,
    };
    expect(avg['focused'], closeTo(45, 0.001));
    expect(avg['tired'], closeTo(10, 0.001));
  });

  test('a session has one note, which can be replaced or removed', () async {
    await session('s1', 600);
    await moods.saveForSession(
        sessionId: 's1', activityDate: '2026-12-05', mood: 'calm', energy: 2);
    await moods.saveForSession(
        sessionId: 's1', activityDate: '2026-12-05', mood: 'inspired', energy: 5);
    final rows = await db.query('mood_entries');
    expect(rows.length, 1);
    expect(rows.first['mood'], 'inspired');
    expect(rows.first['energy'], 5);

    await moods.saveForSession(sessionId: 's1', activityDate: '2026-12-05');
    expect((await db.query('mood_entries')).length, 0);
  });

  test('activity by energy level', () async {
    await drawings.insertDrawing(make('a', '2026-12-05'));
    await drawings.insertDrawing(make('b', '2026-12-05'));
    await drawings.insertDrawing(make('c', '2026-12-04'));
    await moods.add(mood: 'calm', energy: 3, date: '2026-12-05');
    await moods.add(mood: 'tired', energy: 3, date: '2026-12-04');
    await moods.add(mood: 'tired', energy: 1, date: '2026-12-03'); // no drawings
    final MoodInsights i = await moods.insights();
    expect(i.energy[2].entries, 2);
    expect(i.energy[2].averageDrawings, closeTo(1.5, 0.001)); // (2 + 1) / 2
    expect(i.energy[0].entries, 1);
    expect(i.energy[0].averageDrawings, 0);
    expect(i.energy[1].entries, 0);
  });

  test('energy must be between 1 and 5', () async {
    await expectLater(moods.add(mood: 'calm', energy: 6), throwsA(isA<ArgumentError>()));
    await expectLater(moods.add(mood: 'calm', energy: 0), throwsA(isA<ArgumentError>()));
  });

  test('the mood list is the planned one', () {
    expect(moodIds, <String>[
      'calm',
      'focused',
      'inspired',
      'tired',
      'frustrated',
      'low_energy',
    ]);
  });
}
