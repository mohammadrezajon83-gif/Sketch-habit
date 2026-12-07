import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/skill_repository.dart';
import 'package:sketch_habit/domain/drawing_options.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sketch_habit/domain/skills/skill_stat.dart';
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


const String today = '2026-12-05';

Drawing make(
  String id,
  String date, {
  List<String> skills = const <String>[],
  int minutes = 0,
  String? sessionId,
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
    category: null,
    notes: '',
    isFavorite: false,
    skills: skills,
    sessionId: sessionId,
  );
}

void main() {
  sqfliteFfiInit();

  late Database db;
  late DrawingRepository drawings;
  late SkillRepository skills;

  setUp(() async {
    db = await openTestDb();
    drawings = DrawingRepository(() async => db);
    skills = SkillRepository(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  SkillStat statOf(List<SkillStat> all, String id) =>
      all.firstWhere((SkillStat s) => s.skillId == id);

  test('every skill is listed, with zeros when never practised', () async {
    final all = await skills.loadStats(today: today);
    expect(all.length, skillIds.length);
    for (final SkillStat s in all) {
      expect(s.drawings, 0);
      expect(s.activeDays, 0);
      expect(s.minutes, 0);
      expect(s.lastDate, isNull);
      expect(s.confidence, isNull);
    }
  });

  test('practice activity is counted per skill', () async {
    await drawings.insertDrawing(
      make('a', '2026-12-05', skills: <String>['portrait'], minutes: 30),
    );
    await drawings.insertDrawing(
      make('b', '2026-12-04', skills: <String>['portrait', 'color'], minutes: 15),
    );
    await drawings.insertDrawing(
      make('c', '2026-12-04', skills: <String>['portrait'], minutes: 0),
    );
    final all = await skills.loadStats(today: today);

    final SkillStat portrait = statOf(all, 'portrait');
    expect(portrait.drawings, 3);
    expect(portrait.activeDays, 2);
    expect(portrait.minutes, closeTo(45, 0.001));
    expect(portrait.lastDate, '2026-12-05');
    expect(portrait.recentDrawings, 3);

    final SkillStat color = statOf(all, 'color');
    expect(color.drawings, 1);
    expect(color.minutes, closeTo(15, 0.001));

    expect(statOf(all, 'anatomy').drawings, 0);
  });

  test('a session\'s time is shared between its drawings', () async {
    await db.insert('drawing_sessions', <String, Object?>{
      'id': 's1',
      'activity_date': '2026-12-05',
      'started_at': '2026-12-05T09:00:00',
      'status': 'finished',
      'duration_seconds': 3600,
    });
    await drawings.insertDrawing(
      make('c', '2026-12-05',
          skills: <String>['anatomy'], minutes: 99, sessionId: 's1'),
    );
    await drawings.insertDrawing(
      make('d', '2026-12-05',
          skills: <String>['anatomy'], minutes: 99, sessionId: 's1'),
    );
    final SkillStat anatomy = statOf(await skills.loadStats(today: today), 'anatomy');
    // 60 minutes shared by 2 drawings = 30 each = 60 in total.
    // The 99 typed minutes are ignored, they belong to the session.
    expect(anatomy.minutes, closeTo(60, 0.001));
  });

  test('"recent" only counts the last 30 days', () async {
    await drawings.insertDrawing(
      make('new', '2026-12-01', skills: <String>['portrait']),
    );
    await drawings.insertDrawing(
      make('old', '2026-10-20', skills: <String>['portrait']),
    );
    final SkillStat portrait = statOf(await skills.loadStats(today: today), 'portrait');
    expect(portrait.drawings, 2);
    expect(portrait.recentDrawings, 1);
  });

  test('the user\'s own confidence rating', () async {
    await skills.setConfidence('portrait', 3);
    expect(statOf(await skills.loadStats(today: today), 'portrait').confidence, 3);

    await skills.setConfidence('portrait', 5);
    expect(statOf(await skills.loadStats(today: today), 'portrait').confidence, 5);

    await skills.setConfidence('portrait', null);
    expect(statOf(await skills.loadStats(today: today), 'portrait').confidence, isNull);

    await expectLater(
      skills.setConfidence('portrait', 6),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      skills.setConfidence('portrait', 0),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('confidence does not change the practice numbers', () async {
    await drawings.insertDrawing(
      make('a', '2026-12-05', skills: <String>['portrait'], minutes: 10),
    );
    await skills.setConfidence('portrait', 1);
    final SkillStat s = statOf(await skills.loadStats(today: today), 'portrait');
    expect(s.drawings, 1);
    expect(s.minutes, closeTo(10, 0.001));
  });

  test('recent drawings of a skill, newest first, with a limit', () async {
    await drawings.insertDrawing(make('a', '2026-12-01', skills: <String>['color']));
    await drawings.insertDrawing(make('b', '2026-12-03', skills: <String>['color']));
    await drawings.insertDrawing(make('c', '2026-12-02', skills: <String>['color']));
    await drawings.insertDrawing(make('x', '2026-12-04', skills: <String>['portrait']));

    final list = await skills.getRecentDrawings('color');
    expect(list.map((d) => d.id).toList(), <String>['b', 'c', 'a']);
    expect((await skills.getRecentDrawings('color', limit: 2)).length, 2);
  });
}
