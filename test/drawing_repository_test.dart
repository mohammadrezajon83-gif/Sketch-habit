import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/streak_repository.dart';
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
  String id, {
  String date = '2026-12-05',
  String title = '',
  String notes = '',
  String? category,
  List<String> tags = const <String>[],
  bool favorite = false,
  String created = '2026-12-05T10:00:00',
}) {
  return Drawing(
    id: id,
    title: title,
    imagePath: 'images/$id.jpg',
    thumbnailPath: 'thumbs/$id.jpg',
    isCompressed: false,
    createdAt: created,
    activityDate: date,
    durationMinutes: 10,
    category: category,
    notes: notes,
    isFavorite: favorite,
    tags: tags,
  );
}

void main() {
  sqfliteFfiInit();

  late Database db;
  late DrawingRepository repo;
  late StreakRepository streaks;

  setUp(() async {
    db = await openTestDb();
    repo = DrawingRepository(() async => db);
    streaks = StreakRepository(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> activityCount() async {
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM drawing_activities');
    return rows.first['c'] as int;
  }

  group('add', () {
    test('adding a drawing saves it with tags and skills', () async {
      final Drawing d = make('a', title: 'Cat', tags: <String>['cat', 'pet'])
          .copyWith(skills: <String>['portrait']);
      await repo.insertDrawing(d);

      final Drawing? loaded = await repo.getById('a');
      expect(loaded, isNotNull);
      expect(loaded!.title, 'Cat');
      expect(loaded.tags, <String>['cat', 'pet']);
      expect(loaded.skills, <String>['portrait']);
      expect(await activityCount(), 1);
    });

    test('several drawings on one day make ONE activity row', () async {
      await repo.insertDrawing(make('a'));
      await repo.insertDrawing(make('b'));
      await repo.insertDrawing(make('c'));
      expect(await repo.countDrawings(), 3);
      expect(await activityCount(), 1);
    });
  });

  group('edit', () {
    test('editing changes details but not the image paths', () async {
      await repo.insertDrawing(make('a', title: 'Old'));
      final Drawing original = (await repo.getById('a'))!;

      await repo.updateDrawing(
        original.copyWith(title: 'New', notes: 'hello', category: 'portrait'),
      );

      final Drawing changed = (await repo.getById('a'))!;
      expect(changed.title, 'New');
      expect(changed.notes, 'hello');
      expect(changed.category, 'portrait');
      expect(changed.imagePath, 'images/a.jpg');
      expect(changed.thumbnailPath, 'thumbs/a.jpg');
    });

    test('moving the only drawing to another date moves the activity', () async {
      await repo.insertDrawing(make('a', date: '2026-12-05'));
      final Drawing d = (await repo.getById('a'))!;

      await repo.updateDrawing(d.copyWith(activityDate: '2026-12-03'));

      final rows = await db.query('drawing_activities');
      expect(rows.length, 1);
      expect(rows.first['activity_date'], '2026-12-03');
    });

    test('moving one of two drawings keeps the old date active', () async {
      await repo.insertDrawing(make('a', date: '2026-12-05'));
      await repo.insertDrawing(make('b', date: '2026-12-05'));
      final Drawing d = (await repo.getById('a'))!;

      await repo.updateDrawing(d.copyWith(activityDate: '2026-12-03'));

      final rows = await db.query(
        'drawing_activities',
        orderBy: 'activity_date ASC',
      );
      expect(rows.map((r) => r['activity_date']).toList(),
          <Object?>['2026-12-03', '2026-12-05']);
    });

    test('tags can be replaced', () async {
      await repo.insertDrawing(make('a', tags: <String>['one', 'two']));
      final Drawing d = (await repo.getById('a'))!;
      await repo.updateDrawing(d.copyWith(tags: <String>['three']));
      expect((await repo.getById('a'))!.tags, <String>['three']);
    });
  });

  group('delete', () {
    test('deleting returns the drawing so its files can be removed', () async {
      await repo.insertDrawing(make('a'));
      final Drawing? removed = await repo.deleteDrawing('a');
      expect(removed, isNotNull);
      expect(removed!.imagePath, 'images/a.jpg');
      expect(await repo.getById('a'), isNull);
    });

    test('deleting one drawing never touches the others', () async {
      await repo.insertDrawing(make('a', tags: <String>['x']));
      await repo.insertDrawing(make('b', tags: <String>['x']));

      await repo.deleteDrawing('a');

      expect(await repo.getById('b'), isNotNull);
      expect((await repo.getById('b'))!.tags, <String>['x']);
      expect(await activityCount(), 1);
    });

    test('deleting the last drawing of a day removes the activity', () async {
      await repo.insertDrawing(make('a'));
      await repo.deleteDrawing('a');
      expect(await activityCount(), 0);
    });

    test('deleting an unknown id does nothing', () async {
      expect(await repo.deleteDrawing('missing'), isNull);
    });
  });

  group('search, filter and order', () {
    setUp(() async {
      await repo.insertDrawing(make(
        'a',
        title: 'Sleeping cat',
        category: 'animals',
        tags: <String>['cat'],
        created: '2026-12-05T10:01:00',
      ));
      await repo.insertDrawing(make(
        'b',
        title: '100% effort',
        notes: 'quick study',
        category: 'portrait',
        favorite: true,
        date: '2026-12-04',
        created: '2026-12-04T10:00:00',
      ));
      await repo.insertDrawing(make(
        'c',
        title: 'Chair',
        category: 'perspective',
        date: '2026-12-03',
        created: '2026-12-03T10:00:00',
      ));
    });

    test('search finds a title', () async {
      final r = await repo.getPage(
        filter: const DrawingFilter(search: 'chair'),
        limit: 10,
        offset: 0,
      );
      expect(r.map((d) => d.id).toList(), <String>['c']);
    });

    test('search finds notes and tags', () async {
      final notes = await repo.getPage(
        filter: const DrawingFilter(search: 'quick'),
        limit: 10,
        offset: 0,
      );
      expect(notes.map((d) => d.id).toList(), <String>['b']);

      final tag = await repo.getPage(
        filter: const DrawingFilter(search: 'cat'),
        limit: 10,
        offset: 0,
      );
      expect(tag.map((d) => d.id).toList(), <String>['a']);
    });

    test('a percent sign is searched as normal text', () async {
      final r = await repo.getPage(
        filter: const DrawingFilter(search: '%'),
        limit: 10,
        offset: 0,
      );
      expect(r.map((d) => d.id).toList(), <String>['b']);
    });

    test('category filter', () async {
      final r = await repo.getPage(
        filter: const DrawingFilter(category: 'animals'),
        limit: 10,
        offset: 0,
      );
      expect(r.map((d) => d.id).toList(), <String>['a']);
    });

    test('tag filter', () async {
      final r = await repo.getPage(
        filter: const DrawingFilter(tag: 'cat'),
        limit: 10,
        offset: 0,
      );
      expect(r.map((d) => d.id).toList(), <String>['a']);
    });

    test('favorites filter', () async {
      final r = await repo.getPage(
        filter: const DrawingFilter(favoritesOnly: true),
        limit: 10,
        offset: 0,
      );
      expect(r.map((d) => d.id).toList(), <String>['b']);
    });

    test('newest first and oldest first', () async {
      final newest = await repo.getPage(
        filter: const DrawingFilter(),
        limit: 10,
        offset: 0,
      );
      expect(newest.map((d) => d.id).toList(), <String>['a', 'b', 'c']);

      final oldest = await repo.getPage(
        filter: const DrawingFilter(newestFirst: false),
        limit: 10,
        offset: 0,
      );
      expect(oldest.map((d) => d.id).toList(), <String>['c', 'b', 'a']);
    });

    test('pages do not overlap', () async {
      final first = await repo.getPage(
        filter: const DrawingFilter(),
        limit: 2,
        offset: 0,
      );
      final second = await repo.getPage(
        filter: const DrawingFilter(),
        limit: 2,
        offset: 2,
      );
      expect(first.length, 2);
      expect(second.length, 1);
      expect(first.map((d) => d.id).toList(), <String>['a', 'b']);
      expect(second.map((d) => d.id).toList(), <String>['c']);
    });

    test('drawings of one date', () async {
      final r = await repo.getByDate('2026-12-04');
      expect(r.map((d) => d.id).toList(), <String>['b']);
    });

    test('top tags', () async {
      expect(await repo.topTags(), <String>['cat']);
    });
  });

  group('streak from stored data', () {
    test('streak follows the drawings and the record never goes down', () async {
      for (final String date in <String>[
        '2026-12-03',
        '2026-12-04',
        '2026-12-05',
      ]) {
        await repo.insertDrawing(make('id$date', date: date));
      }

      final StreakSummary before = await streaks.load(today: '2026-12-05');
      expect(before.result.currentStreak, 3);
      expect(before.longestRecord, 3);

      for (final String date in <String>[
        '2026-12-03',
        '2026-12-04',
        '2026-12-05',
      ]) {
        await repo.deleteDrawing('id$date');
      }

      final StreakSummary after = await streaks.load(today: '2026-12-05');
      expect(after.result.currentStreak, 0);
      expect(after.result.totalActiveDays, 0);
      expect(after.longestRecord, 3);
    });

    test('a stored freeze keeps the streak alive', () async {
      await repo.insertDrawing(make('a', date: '2026-12-03'));
      await repo.insertDrawing(make('b', date: '2026-12-05'));
      await db.insert('streak_freezes', {
        'protected_date': '2026-12-04',
        'used_at': '2026-12-05T08:00:00',
      });

      final StreakSummary s = await streaks.load(today: '2026-12-05');
      expect(s.result.currentStreak, 2);
      expect(s.result.totalActiveDays, 2);
      expect(s.result.currentStreakCalendarDays, 3);
    });

    test('a stored rest day keeps the streak alive', () async {
      await repo.insertDrawing(make('a', date: '2026-12-04')); // Friday
      await repo.insertDrawing(make('b', date: '2026-12-06')); // Sunday
      await db.insert('weekly_rest_days', {
        'week_start': '2026-11-30',
        'rest_date': '2026-12-05', // Saturday
        'chosen_at': '2026-12-01T08:00:00',
      });

      final StreakSummary s = await streaks.load(today: '2026-12-06');
      expect(s.result.currentStreak, 2);
    });
  });
}
