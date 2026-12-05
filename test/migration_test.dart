import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('upgrading from version 1 keeps all existing data', () async {
    final Directory dir = Directory.systemTemp.createTempSync('sketch_migrate_');
    final String path = p.join(dir.path, 'test.db');

    try {
      // An old phone: database created at version 1.
      final Database v1 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: AppDatabase.configure,
          onCreate: AppDatabase.create,
        ),
      );
      await v1.insert('drawings', <String, Object?>{
        'id': 'old',
        'title': 'Old drawing',
        'image_path': 'images/old.jpg',
        'created_at': '2026-12-01T10:00:00',
        'activity_date': '2026-12-01',
      });
      await v1.insert('drawing_activities', <String, Object?>{
        'activity_date': '2026-12-01',
        'created_at': '2026-12-01T10:00:00',
      });
      await v1.close();

      // The app is updated: open again at the latest version.
      final Database latest = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: latestSchemaVersion,
          onConfigure: AppDatabase.configure,
          onCreate: AppDatabase.create,
          onUpgrade: AppDatabase.upgrade,
        ),
      );

      final List<Map<String, Object?>> drawings = await latest.query('drawings');
      expect(drawings.length, 1);
      expect(drawings.first['title'], 'Old drawing');
      expect((await latest.query('drawing_activities')).length, 1);

      final List<Map<String, Object?>> tables = await latest.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final Set<String> names =
          tables.map((Map<String, Object?> r) => r['name'] as String).toSet();
      expect(names.contains('freeze_grants'), isTrue);
      expect(names.contains('weekly_rest_days'), isTrue);
      expect(await latest.getVersion(), latestSchemaVersion);

      await latest.close();
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
