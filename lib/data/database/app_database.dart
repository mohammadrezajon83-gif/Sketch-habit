import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'schema_migrations.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String fileName = 'sketch_habit.db';

  Future<Database>? _opening;

  /// Opens the database once and reuses it.
  Future<Database> get database {
    _opening ??= _open();
    return _opening!;
  }

  Future<Database> _open() async {
    final String dir = await getDatabasesPath();
    final String path = p.join(dir, fileName);
    return openDatabase(
      path,
      version: latestSchemaVersion,
      onConfigure: configure,
      onCreate: create,
      onUpgrade: upgrade,
    );
  }

  /// Turns on foreign keys (needed for delete rules).
  static Future<void> configure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> create(Database db, int version) async {
    await _runMigrations(db, 0, version);
  }

  static Future<void> upgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    await _runMigrations(db, oldVersion, newVersion);
  }

  static Future<void> _runMigrations(Database db, int from, int to) async {
    for (int version = from + 1; version <= to; version++) {
      for (final String sql in schemaMigrations[version - 1]) {
        await db.execute(sql);
      }
    }
  }
}
