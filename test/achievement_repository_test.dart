import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/achievement_repository.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/settings_repository.dart';
import 'package:sketch_habit/domain/achievements/achievement_defs.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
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
  late DrawingRepository drawings;
  late AchievementRepository achievements;
  int ticks = 0;

  setUp(() async {
    db = await openTestDb();
    drawings = DrawingRepository(() async => db);
    ticks = 0;
    achievements = AchievementRepository(
      () async => db,
      now: () {
        ticks += 1;
        return DateTime(2026, 12, 5, 12).add(Duration(seconds: ticks));
      },
    );
  });

  tearDown(() async {
    await db.close();
  });

  Set<String> ids(List<AchievementDef> list) => list.map((d) => d.id).toSet();

  test('nothing is unlocked with no data', () async {
    expect(await achievements.evaluateAndUnlock(), isEmpty);
    final statuses = await achievements.loadStatuses();
    expect(statuses.length, 25);
    expect(statuses.every((s) => !s.unlocked), isTrue);
  });

  test('10 drawings unlock the 10 drawings badge', () async {
    for (int i = 1; i <= 10; i++) {
      await drawings.insertDrawing(make('d$i', '2026-12-05'));
    }
    expect(ids(await achievements.evaluateAndUnlock()), <String>{'drawings_10'});
  });

  test('the streak record unlocks streak badges', () async {
    await SettingsStore.set(db, SettingKeys.longestStreakRecord, '7');
    expect(
      ids(await achievements.evaluateAndUnlock()),
      <String>{'streak_1', 'streak_7'},
    );
  });

  test('an achievement is never unlocked twice and keeps its date', () async {
    await SettingsStore.set(db, SettingKeys.longestStreakRecord, '1');
    expect(ids(await achievements.evaluateAndUnlock()), <String>{'streak_1'});
    final String firstDate = (await db.query('achievements')).first['unlocked_at'] as String;

    expect(await achievements.evaluateAndUnlock(), isEmpty);
    expect(await achievements.evaluateAndUnlock(), isEmpty);

    final rows = await db.query('achievements');
    expect(rows.length, 1);
    expect(rows.first['unlocked_at'], firstDate);
  });

  test('deleting drawings never takes an achievement away', () async {
    for (int i = 1; i <= 10; i++) {
      await drawings.insertDrawing(make('d$i', '2026-12-05'));
    }
    await achievements.evaluateAndUnlock();
    for (int i = 1; i <= 10; i++) {
      await drawings.deleteDrawing('d$i');
    }
    expect(await achievements.evaluateAndUnlock(), isEmpty);
    final statuses = await achievements.loadStatuses();
    final s = statuses.firstWhere((x) => x.def.id == 'drawings_10');
    expect(s.unlocked, isTrue);
    expect(s.unlockedAt, isNotNull);
  });

  test('5 drawing days in one week unlock the week badge', () async {
    // Monday 11-30 to Friday 12-04
    for (final String d in <String>[
      '2026-11-30',
      '2026-12-01',
      '2026-12-02',
      '2026-12-03',
      '2026-12-04',
    ]) {
      await drawings.insertDrawing(make('d$d', d));
    }
    final AchievementMetrics m = await achievements.loadMetrics();
    expect(m.bestWeekDays, 5);
    expect(m.bestMonthDays, 4); // December: 4 of the 5 days
    expect(m.totalActiveDays, 5);
    expect(ids(await achievements.evaluateAndUnlock()),
        <String>{'consistency_week_5'});
  });

  test('practice hours come from sessions and from drawings without a session',
      () async {
    await db.insert('drawing_sessions', <String, Object?>{
      'id': 's1',
      'activity_date': '2026-12-05',
      'started_at': '2026-12-05T08:00:00',
      'status': 'finished',
      'duration_seconds': 9 * 3600,
    });
    await drawings.insertDrawing(
      make('a', '2026-12-05').copyWith(durationMinutes: 60),
    );
    final AchievementMetrics m = await achievements.loadMetrics();
    expect(m.totalHours, closeTo(10, 0.001));
    expect(ids(await achievements.evaluateAndUnlock()), <String>{'hours_10'});
  });

  test('finished challenges count towards the challenge badges', () async {
    await db.insert('weekly_challenges', <String, Object?>{
      'id': 'drawings_5:2026-11-30',
      'challenge_key': 'drawings_5',
      'week_start': '2026-11-30',
      'target': 5,
      'completed_at': '2026-12-04T10:00:00',
    });
    expect((await achievements.loadMetrics()).completedChallenges, 1);
    expect(ids(await achievements.evaluateAndUnlock()), <String>{'challenges_1'});
  });
}
