import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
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

void main() {
  sqfliteFfiInit();

  late Database db;

  setUp(() async {
    db = await openTestDb();
  });

  tearDown(() async {
    await db.close();
  });

  test('database has the latest version', () async {
    expect(await db.getVersion(), latestSchemaVersion);
  });

  test('all 14 tables are created', () async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final names = rows.map((r) => r['name'] as String).toSet();

    const expected = {
      'app_settings',
      'drawing_sessions',
      'drawing_prompts',
      'drawings',
      'drawing_tags',
      'drawing_skills',
      'drawing_activities',
      'streak_history',
      'streak_freezes',
      'rest_days',
      'achievements',
      'user_skills',
      'weekly_challenges',
      'mood_entries',
    };
    expect(names.containsAll(expected), isTrue);
  });

  test('duplicate activity date is rejected', () async {
    await db.insert('drawing_activities', {
      'activity_date': '2026-12-05',
      'created_at': '2026-12-05T10:00:00',
    });
    await expectLater(
      db.insert('drawing_activities', {
        'activity_date': '2026-12-05',
        'created_at': '2026-12-05T11:00:00',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('same date cannot be frozen twice', () async {
    await db.insert('streak_freezes', {
      'protected_date': '2026-12-04',
      'used_at': '2026-12-05T09:00:00',
    });
    await expectLater(
      db.insert('streak_freezes', {
        'protected_date': '2026-12-04',
        'used_at': '2026-12-05T09:30:00',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('achievement cannot unlock twice', () async {
    await db.insert('achievements', {
      'achievement_id': 'streak_7',
      'unlocked_at': '2026-12-05T09:00:00',
    });
    await expectLater(
      db.insert('achievements', {
        'achievement_id': 'streak_7',
        'unlocked_at': '2026-12-06T09:00:00',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('deleting a drawing removes only its own tags', () async {
    for (final id in ['a', 'b']) {
      await db.insert('drawings', {
        'id': id,
        'image_path': '/img/$id.jpg',
        'created_at': '2026-12-05T10:00:00',
        'activity_date': '2026-12-05',
      });
      await db.insert('drawing_tags', {'drawing_id': id, 'tag': 'cat'});
    }

    await db.delete('drawings', where: 'id = ?', whereArgs: ['a']);

    final tags = await db.query('drawing_tags');
    expect(tags.length, 1);
    expect(tags.first['drawing_id'], 'b');
  });
}
