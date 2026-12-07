import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/challenge_repository.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/domain/challenges/challenge_templates.dart';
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


// 2026-12-05 is a Saturday. The week is 2026-11-30 .. 2026-12-06.
const String today = '2026-12-05';
const String weekStart = '2026-11-30';

Drawing make(
  String id,
  String date, {
  String? category,
  int minutes = 0,
  List<String> skills = const <String>[],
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
    category: category,
    notes: '',
    isFavorite: false,
    skills: skills,
    sessionId: sessionId,
  );
}

void main() {
  sqfliteFfiInit();

  group('which challenges are offered', () {
    test('three different ones, the same every time for a week', () {
      final a = challengesForWeek(weekStart);
      final b = challengesForWeek(weekStart);
      expect(a.length, 3);
      expect(a.map((t) => t.key).toSet().length, 3);
      expect(a.map((t) => t.key).toList(), b.map((t) => t.key).toList());
    });

    test('they change from week to week and all appear over time', () {
      final Set<String> seen = <String>{};
      String week = weekStart;
      String? previousFirst;
      for (int i = 0; i < 7; i++) {
        final list = challengesForWeek(week);
        seen.addAll(list.map((t) => t.key));
        if (previousFirst != null) {
          expect(list.first.key, isNot(previousFirst));
        }
        previousFirst = list.first.key;
        final DateTime d = DateTime.parse(week).add(const Duration(days: 7));
        week = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      }
      expect(seen.length, challengeTemplates.length);
    });

    test('the plan examples exist', () {
      final keys = challengeTemplates.map((t) => t.key).toSet();
      expect(keys.containsAll(<String>{
        'sessions_5',
        'portraits_7',
        'gestures_10',
        'anatomy_days_4',
        'minutes_120',
      }), isTrue);
    });
  });

  group('with a database', () {
    late Database db;
    late DrawingRepository drawings;
    late ChallengeRepository challenges;

    setUp(() async {
      db = await openTestDb();
      drawings = DrawingRepository(() async => db);
      challenges = ChallengeRepository(() async => db);
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> session(String id, String date, int seconds,
        {String status = 'finished'}) async {
      await db.insert('drawing_sessions', <String, Object?>{
        'id': id,
        'activity_date': date,
        'started_at': '${date}T09:00:00',
        'status': status,
        'duration_seconds': seconds,
      });
    }

    test('this week\'s challenges are created once', () async {
      await challenges.ensureWeek(today);
      await challenges.ensureWeek(today);
      expect((await db.query('weekly_challenges')).length, 3);
      final week = await challenges.loadWeek(today);
      expect(week.length, 3);
      expect(week.every((c) => c.progress == 0 && !c.isCompleted), isTrue);
    });

    test('sessions are counted for this week only', () async {
      await session('a', '2026-12-01', 600);
      await session('b', '2026-12-04', 600);
      await session('old', '2026-11-25', 600);
      await session('running', '2026-12-05', 0, status: 'running');
      const t = ChallengeTemplate('x', 'sessions', null, 5);
      expect(await challenges.measure(t, weekStart), 2);
    });

    test('drawings of one category are counted', () async {
      await drawings.insertDrawing(make('a', '2026-12-01', category: 'portrait'));
      await drawings.insertDrawing(make('b', '2026-12-02', category: 'portrait'));
      await drawings.insertDrawing(make('c', '2026-12-02', category: 'portrait'));
      await drawings.insertDrawing(make('old', '2026-11-20', category: 'portrait'));
      await drawings.insertDrawing(make('other', '2026-12-02', category: 'animals'));
      const t = ChallengeTemplate('x', 'category_drawings', 'portrait', 7);
      expect(await challenges.measure(t, weekStart), 3);
    });

    test('anatomy days count different days, by skill or category', () async {
      await drawings.insertDrawing(
        make('a', '2026-12-01', skills: <String>['anatomy']),
      );
      await drawings.insertDrawing(
        make('b', '2026-12-01', skills: <String>['anatomy']),
      );
      await drawings.insertDrawing(make('c', '2026-12-03', category: 'anatomy'));
      await drawings.insertDrawing(make('d', '2026-12-04', category: 'portrait'));
      const t = ChallengeTemplate('x', 'skill_days', 'anatomy', 4);
      expect(await challenges.measure(t, weekStart), 2);
    });

    test('minutes: sessions plus drawings without a session', () async {
      await session('s1', '2026-12-02', 30 * 60);
      await drawings.insertDrawing(make('a', '2026-12-03', minutes: 45));
      // This drawing belongs to the session, so its own 30 minutes are ignored.
      await drawings.insertDrawing(
        make('b', '2026-12-02', minutes: 30, sessionId: 's1'),
      );
      const t = ChallengeTemplate('x', 'minutes', null, 120);
      expect(await challenges.measure(t, weekStart), 75);
    });

    test('drawings and drawing days', () async {
      await drawings.insertDrawing(make('a', '2026-12-01'));
      await drawings.insertDrawing(make('b', '2026-12-01'));
      await drawings.insertDrawing(make('c', '2026-12-02'));
      expect(
        await challenges.measure(
          const ChallengeTemplate('x', 'drawings', null, 5),
          weekStart,
        ),
        3,
      );
      expect(
        await challenges.measure(
          const ChallengeTemplate('x', 'active_days', null, 5),
          weekStart,
        ),
        2,
      );
    });

    test('a reached challenge is completed once and stays completed', () async {
      // Make sure the "save 5 drawings" challenge exists this week.
      await db.insert(
        'weekly_challenges',
        <String, Object?>{
          'id': 'drawings_5:$weekStart',
          'challenge_key': 'drawings_5',
          'week_start': weekStart,
          'target': 5,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      for (int i = 1; i <= 5; i++) {
        await drawings.insertDrawing(make('d$i', '2026-12-0${i > 4 ? 4 : i}'));
      }

      final done = await challenges.evaluate(today);
      expect(done.map((c) => c.id), contains('drawings_5:$weekStart'));
      expect(await challenges.evaluate(today), isEmpty);
      final int count = await challenges.completedCount();
      expect(count, greaterThanOrEqualTo(1));

      // Deleting drawings later does not undo a finished challenge.
      for (int i = 1; i <= 5; i++) {
        await drawings.deleteDrawing('d$i');
      }
      await challenges.evaluate(today);
      expect(await challenges.completedCount(), count);
    });

    test('an unfinished challenge costs nothing', () async {
      await challenges.ensureWeek(today);
      // A later week simply has its own, fresh challenges.
      await challenges.ensureWeek('2026-12-14');
      expect(await challenges.completedCount(), 0);
      expect((await db.query('weekly_challenges')).length, 6);
    });
  });
}
