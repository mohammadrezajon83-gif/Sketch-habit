import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/memories_repository.dart';
import 'package:sketch_habit/domain/memories/memory_models.dart';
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

Drawing make(
  String id,
  String date, {
  String? category,
  bool favorite = false,
  int minutes = 0,
  List<String> skills = const <String>[],
  String time = '10:00:00',
}) {
  return Drawing(
    id: id,
    title: 'T$id',
    imagePath: 'images/$id.jpg',
    thumbnailPath: null,
    isCompressed: false,
    createdAt: '${date}T$time',
    activityDate: date,
    durationMinutes: minutes,
    category: category,
    notes: '',
    isFavorite: favorite,
    skills: skills,
  );
}

void main() {
  sqfliteFfiInit();

  late Database db;
  late DrawingRepository drawings;
  late MemoriesRepository memories;

  setUp(() async {
    db = await openTestDb();
    drawings = DrawingRepository(() async => db);
    memories = MemoriesRepository(() async => db, now: () => DateTime(2026, 12, 31, 12));
  });

  tearDown(() async {
    await db.close();
  });

  group('before and after', () {
    setUp(() async {
      await drawings.insertDrawing(make('a1', '2025-05-05', category: 'anatomy'));
      await drawings.insertDrawing(make('p1', '2026-01-10', category: 'portrait'));
      await drawings.insertDrawing(make('p2', '2026-06-01', category: 'portrait'));
      await drawings.insertDrawing(make('p3', '2026-12-01', category: 'portrait'));
    });

    test('first and latest overall', () async {
      final DrawingPair pair = await memories.firstAndLatest();
      expect(pair.first!.id, 'a1');
      expect(pair.latest!.id, 'p3');
    });

    test('first and latest of one category', () async {
      final DrawingPair pair = await memories.firstAndLatest(category: 'portrait');
      expect(pair.first!.id, 'p1');
      expect(pair.latest!.id, 'p3');
    });

    test('first and latest of one skill', () async {
      await drawings.insertDrawing(make('s1', '2026-02-01', skills: <String>['color']));
      await drawings.insertDrawing(make('s2', '2026-09-01', skills: <String>['color']));
      final DrawingPair pair = await memories.firstAndLatest(skill: 'color');
      expect(pair.first!.id, 's1');
      expect(pair.latest!.id, 's2');
    });

    test('one drawing is not a pair', () async {
      final DrawingPair pair = await memories.firstAndLatest(category: 'anatomy');
      expect(pair.first!.id, 'a1');
      expect(pair.latest, isNull);
    });

    test('nothing in a category', () async {
      final DrawingPair pair = await memories.firstAndLatest(category: 'animals');
      expect(pair.first, isNull);
      expect(pair.latest, isNull);
    });

    test('the latest drawing', () async {
      expect((await memories.latestDrawing())!.id, 'p3');
    });
  });

  group('on this day', () {
    test('finds the same day in earlier months and years', () async {
      await drawings.insertDrawing(make('m1', '2026-11-05'));
      await drawings.insertDrawing(make('m6', '2026-06-05'));
      await drawings.insertDrawing(make('y1', '2025-12-05'));
      await drawings.insertDrawing(make('y3', '2023-12-05'));
      await drawings.insertDrawing(make('other', '2026-11-06'));
      await drawings.insertDrawing(make('today', '2026-12-05'));

      final items = await memories.onThisDay('2026-12-05');
      expect(items.map((i) => i.drawing.id).toList(), <String>['m1', 'm6', 'y1', 'y3']);
      expect(items.map((i) => i.monthsBack).toList(), <int>[1, 6, 12, 36]);
    });

    test('short months work', () async {
      await drawings.insertDrawing(make('feb', '2026-02-28'));
      final items = await memories.onThisDay('2026-03-31');
      expect(items.length, 1);
      expect(items.first.monthsBack, 1);
    });

    test('nothing yet', () async {
      expect(await memories.onThisDay('2026-12-05'), isEmpty);
    });
  });

  group('monthly recap', () {
    setUp(() async {
      await drawings.insertDrawing(
        make('a', '2026-12-01', category: 'portrait', favorite: true, minutes: 30),
      );
      await drawings.insertDrawing(make('b', '2026-12-02', category: 'portrait', minutes: 15));
      await drawings.insertDrawing(make('c', '2026-12-03', category: 'animals'));
      await drawings.insertDrawing(make('d', '2026-12-05', category: 'portrait', favorite: true));
      await drawings.insertDrawing(make('old', '2026-11-20', category: 'animals'));

      await db.insert('drawing_sessions', <String, Object?>{
        'id': 's1',
        'activity_date': '2026-12-02',
        'started_at': '2026-12-02T09:00:00',
        'status': 'finished',
        'duration_seconds': 30 * 60,
      });
      await db.insert('achievements', <String, Object?>{
        'achievement_id': 'streak_1',
        'unlocked_at': '2026-12-01T10:00:00',
      });
      await db.insert('weekly_challenges', <String, Object?>{
        'id': 'drawings_5:2026-11-30',
        'challenge_key': 'drawings_5',
        'week_start': '2026-11-30',
        'target': 5,
        'completed_at': '2026-12-04T10:00:00',
      });
    });

    test('numbers come from this month only', () async {
      final MonthRecap r = await memories.loadRecap('2026-12', today: '2026-12-31');
      expect(r.totalDrawings, 4);
      expect(r.activeDays, 4);
      // 12-01, 12-02, 12-03 in a row, then a gap, then 12-05
      expect(r.longestStreak, 3);
      // 30 + 15 minutes on drawings + 30 minutes session
      expect(r.hours, closeTo(75 / 60, 0.001));
      expect(r.topCategories.first.category, 'portrait');
      expect(r.topCategories.first.count, 3);
      expect(r.topCategories[1].category, 'animals');
      expect(r.favorites.map((d) => d.id).toList(), <String>['a', 'd']);
      expect(r.milestones.map((m) => m.achievementId).toList(), <String>['streak_1']);
      expect(r.challengesCompleted, 1);
    });

    test('another month is separate', () async {
      final MonthRecap r = await memories.loadRecap('2026-11', today: '2026-12-31');
      expect(r.totalDrawings, 1);
      expect(r.milestones, isEmpty);
    });

    test('highlights are suggested until the user chooses', () async {
      final MonthRecap r = await memories.loadRecap('2026-12', today: '2026-12-31');
      expect(r.highlightsChosen, isFalse);
      // favorites first, then the newest others
      expect(r.highlights.map((d) => d.id).toList().take(2), <String>['a', 'd']);
      expect(r.highlights.length, 4);
    });

    test('the user can choose highlights, in their own order', () async {
      await memories.saveHighlights('2026-12', <String>['c', 'a']);
      final MonthRecap r = await memories.loadRecap('2026-12', today: '2026-12-31');
      expect(r.highlightsChosen, isTrue);
      expect(r.highlights.map((d) => d.id).toList(), <String>['c', 'a']);
    });

    test('at most 6 highlights are kept', () async {
      for (int i = 1; i <= 8; i++) {
        await drawings.insertDrawing(make('x$i', '2026-12-0${i > 9 ? 9 : i}'));
      }
      final all = <String>['a', 'b', 'c', 'd', 'x1', 'x2', 'x3', 'x4'];
      await memories.saveHighlights('2026-12', all);
      final MonthRecap r = await memories.loadRecap('2026-12', today: '2026-12-31');
      expect(r.highlights.length, 6);
    });

    test('a deleted drawing disappears from the highlights', () async {
      await memories.saveHighlights('2026-12', <String>['a', 'b']);
      await drawings.deleteDrawing('a');
      final MonthRecap r = await memories.loadRecap('2026-12', today: '2026-12-31');
      expect(r.highlights.map((d) => d.id).toList(), <String>['b']);
    });

    test('a recap is only final after the user marks it', () async {
      expect((await memories.loadRecap('2026-12', today: '2026-12-31')).isFinal, isFalse);

      await memories.finalizeRecap('2026-12');
      expect((await memories.loadRecap('2026-12', today: '2026-12-31')).isFinal, isTrue);

      // A final recap cannot be changed by accident.
      await expectLater(
        memories.saveHighlights('2026-12', <String>['a']),
        throwsA(isA<StateError>()),
      );

      await memories.reopenRecap('2026-12');
      await memories.saveHighlights('2026-12', <String>['a']);
      final MonthRecap r = await memories.loadRecap('2026-12', today: '2026-12-31');
      expect(r.isFinal, isFalse);
      expect(r.highlights.map((d) => d.id).toList(), <String>['a']);
    });

    test('the list of months with their state', () async {
      await memories.finalizeRecap('2026-11');
      final List<RecapSummary> months = await memories.recapMonths();
      expect(months.map((m) => m.monthKey).toList(), <String>['2026-12', '2026-11']);
      expect(months[0].drawings, 4);
      expect(months[0].finalized, isFalse);
      expect(months[1].finalized, isTrue);
    });
  });

  group('timeline and events', () {
    test('months from drawings, achievements and events, newest first', () async {
      await drawings.insertDrawing(make('a', '2026-12-05'));
      await drawings.insertDrawing(make('b', '2026-10-01'));
      await db.insert('achievements', <String, Object?>{
        'achievement_id': 'streak_1',
        'unlocked_at': '2026-11-15T10:00:00',
      });
      await memories.addEvent(date: '2026-09-02', title: 'Started a course');

      expect(await memories.timelineMonths(),
          <String>['2026-12', '2026-11', '2026-10', '2026-09']);
    });

    test('one month of the timeline', () async {
      await drawings.insertDrawing(make('a', '2026-12-05'));
      await drawings.insertDrawing(make('b', '2026-12-05'));
      await drawings.insertDrawing(make('c', '2026-12-02'));
      await memories.addEvent(date: '2026-12-03', title: 'Visited a museum');
      final TimelineMonth m = await memories.loadTimelineMonth('2026-12');
      expect(m.drawings.length, 3);
      expect(m.activeDays, 2);
      expect(m.events.map((e) => e.title).toList(), <String>['Visited a museum']);
    });

    test('your own events: add, edit, delete', () async {
      await memories.addEvent(date: '2026-12-03', title: '  First exhibition ', notes: ' small ');
      ArtEvent e = (await memories.eventsOfMonth('2026-12')).single;
      expect(e.title, 'First exhibition');
      expect(e.notes, 'small');

      await memories.updateEvent(e.id, date: '2026-12-10', title: 'Exhibition', notes: '');
      e = (await memories.eventsOfMonth('2026-12')).single;
      expect(e.date, '2026-12-10');
      expect(e.title, 'Exhibition');

      await memories.deleteEvent(e.id);
      expect(await memories.eventsOfMonth('2026-12'), isEmpty);
    });

    test('an event needs a title and a valid date', () async {
      await expectLater(
        memories.addEvent(date: '2026-12-03', title: '  '),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        memories.addEvent(date: 'nope', title: 'x'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('an empty app has an empty timeline', () async {
      expect(await memories.timelineMonths(), isEmpty);
    });
  });

  test('the database has the version 4 tables', () async {
    final rows = await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'");
    final Set<String> names = rows.map((r) => r['name'] as String).toSet();
    expect(names.containsAll(<String>{'monthly_recaps', 'art_events'}), isTrue);
    expect(latestSchemaVersion, 4);
  });
}
