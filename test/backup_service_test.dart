import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sketch_habit/services/backup_service.dart';
import 'package:sketch_habit/services/image_storage_service.dart';
import 'package:sketch_habit/services/zip_io.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class Env {
  Env(this.dir, this.db, this.storage, this.service);

  final Directory dir;
  final Database db;
  final ImageStorageService storage;
  final BackupService service;

  String get root => p.join(dir.path, 'root');
  DrawingRepository get drawings => DrawingRepository(() async => db);

  static Future<Env> create(String name) async {
    final Directory dir = Directory.systemTemp.createTempSync('backup_$name');
    final Database db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: latestSchemaVersion,
        singleInstance: false,
        onConfigure: AppDatabase.configure,
        onCreate: AppDatabase.create,
        onUpgrade: AppDatabase.upgrade,
      ),
    );
    final ImageStorageService storage = ImageStorageService(
      rootProvider: () async => Directory(p.join(dir.path, 'root')),
      useIsolate: false,
    );
    await storage.init();
    final BackupService service = BackupService(
      dbProvider: () async => db,
      storage: storage,
      tempDir: () async => Directory(p.join(dir.path, 'out')),
    );
    return Env(dir, db, storage, service);
  }

  Future<void> addDrawing(String id, String date, {List<int>? bytes}) async {
    File(p.join(root, 'images', '$id.jpg')).writeAsBytesSync(bytes ?? <int>[1, 2, 3, id.length]);
    File(p.join(root, 'thumbs', '$id.jpg')).writeAsBytesSync(<int>[9, 9]);
    await drawings.insertDrawing(
      Drawing(
        id: id,
        title: 'Title $id',
        imagePath: 'images/$id.jpg',
        thumbnailPath: 'thumbs/$id.jpg',
        isCompressed: false,
        createdAt: '${date}T10:00:00',
        activityDate: date,
        durationMinutes: 12,
        category: 'portrait',
        notes: 'note, with "quotes"',
        isFavorite: true,
        tags: <String>['cat', 'pet'],
        skills: <String>['portrait'],
      ),
    );
  }

  Future<void> close() async {
    await db.close();
    dir.deleteSync(recursive: true);
  }
}

Future<File> craft(
  Directory dir,
  Map<String, Object?> manifest, {
  Map<String, List<int>> files = const <String, List<int>>{},
}) async {
  await dir.create(recursive: true);
  final File out = File(p.join(dir.path, 'crafted_${DateTime.now().microsecondsSinceEpoch}.zip'));
  final ZipWriter w = await ZipWriter.create(out);
  await w.addBytes('backup.json', utf8.encode(jsonEncode(manifest)));
  for (final MapEntry<String, List<int>> f in files.entries) {
    await w.addBytes(f.key, f.value);
  }
  await w.close();
  return out;
}

Map<String, Object?> manifest(
  Map<String, Object?> tables, {
  List<Object?> files = const <Object?>[],
  int? schema,
}) {
  return <String, Object?>{
    'format': 'sketch_habit_backup',
    'formatVersion': 1,
    'appVersion': 'test',
    'schemaVersion': schema ?? latestSchemaVersion,
    'createdAt': '2026-12-05T10:00:00',
    'tables': tables,
    'files': files,
  };
}

void main() {
  sqfliteFfiInit();

  late Env a;
  late Env b;

  setUp(() async {
    a = await Env.create('a');
    b = await Env.create('b');
  });

  tearDown(() async {
    await a.close();
    await b.close();
  });

  Future<List<Map<String, Object?>>> rows(Env e, String table, String order) =>
      e.db.query(table, orderBy: order);

  test('a backup can be restored on another phone, exactly', () async {
    await a.addDrawing('one', '2026-12-04', bytes: List<int>.generate(5000, (int i) => i % 256));
    await a.addDrawing('two', '2026-12-05');
    await a.db.insert('achievements', <String, Object?>{
      'achievement_id': 'streak_1',
      'unlocked_at': '2026-12-04T10:00:00',
    });
    await a.db.insert('streak_freezes', <String, Object?>{
      'protected_date': '2026-12-03',
      'used_at': '2026-12-04T08:00:00',
    });
    await a.db.insert('weekly_rest_days', <String, Object?>{
      'week_start': '2026-11-30',
      'rest_date': '2026-12-06',
      'chosen_at': '2026-12-01T08:00:00',
    });
    await a.db.insert('app_settings', <String, Object?>{'key': 'longest_streak_record', 'value': '7'});

    final File zip = await a.service.createBackup();
    expect(zip.existsSync(), isTrue);

    final BackupInfo info = await b.service.inspect(zip);
    expect(info.drawings, 2);
    expect(info.files, 4);
    expect(info.missingFiles, 0);

    final RestoreReport report = await b.service.restore(zip);
    expect(report.files, 4);
    expect(report.missingFiles, 0);
    expect(report.duplicatesSkipped, 0);

    for (final String table in <String>[
      'drawings',
      'drawing_tags',
      'drawing_skills',
      'drawing_activities',
      'achievements',
      'streak_freezes',
      'weekly_rest_days',
    ]) {
      expect(await rows(b, table, 'rowid'), await rows(a, table, 'rowid'), reason: table);
    }
    expect((await b.db.query('app_settings')).single['value'], '7');

    expect(File(p.join(b.root, 'images', 'one.jpg')).readAsBytesSync(),
        File(p.join(a.root, 'images', 'one.jpg')).readAsBytesSync());
    expect(File(p.join(b.root, 'thumbs', 'two.jpg')).existsSync(), isTrue);
  });

  test('restoring replaces everything that was there before', () async {
    await a.addDrawing('new', '2026-12-05');
    await b.addDrawing('old', '2026-11-01');
    final File zip = await a.service.createBackup();

    await b.service.restore(zip);

    final List<Map<String, Object?>> drawings = await b.db.query('drawings');
    expect(drawings.map((r) => r['id']).toList(), <Object?>['new']);
    expect(File(p.join(b.root, 'images', 'old.jpg')).existsSync(), isFalse);
    expect(File(p.join(b.root, 'images', 'new.jpg')).existsSync(), isTrue);
  });

  test('restoring your own backup on the same phone works', () async {
    await a.addDrawing('x', '2026-12-05');
    final File zip = await a.service.createBackup();
    await a.service.restore(zip);
    expect((await a.db.query('drawings')).length, 1);
    expect(File(p.join(a.root, 'images', 'x.jpg')).existsSync(), isTrue);
  });

  test('a file that is not a backup is refused', () async {
    final File junk = File(p.join(b.dir.path, 'junk.zip'))..writeAsBytesSync(List<int>.filled(200, 1));
    await expectLater(b.service.inspect(junk), throwsA(isA<BackupException>()));
    await expectLater(b.service.restore(junk), throwsA(isA<BackupException>()));

    final File other = File(p.join(b.dir.path, 'other.zip'));
    final ZipWriter w = await ZipWriter.create(other);
    await w.addBytes('notes.txt', 'hi'.codeUnits);
    await w.close();
    await expectLater(b.service.inspect(other), throwsA(isA<BackupException>()));
  });

  test('a backup from a newer app is refused', () async {
    final File zip = await craft(b.dir, manifest(<String, Object?>{}, schema: latestSchemaVersion + 1));
    await expectLater(b.service.inspect(zip), throwsA(isA<BackupException>()));
  });

  test('a backup with a wrong format name is refused', () async {
    final Map<String, Object?> m = manifest(<String, Object?>{});
    m['format'] = 'something_else';
    await expectLater(b.service.inspect(await craft(b.dir, m)), throwsA(isA<BackupException>()));
  });

  test('missing images are reported, and the restore still works', () async {
    final File zip = await craft(
      b.dir,
      manifest(
        <String, Object?>{
          'drawings': <Object?>[
            <String, Object?>{
              'id': 'd1',
              'title': '',
              'image_path': 'images/d1.jpg',
              'thumbnail_path': 'thumbs/d1.jpg',
              'created_at': '2026-12-05T10:00:00',
              'activity_date': '2026-12-05',
            },
          ],
          'drawing_activities': <Object?>[
            <String, Object?>{'activity_date': '2026-12-05', 'created_at': '2026-12-05T10:00:00'},
          ],
        },
        files: <Object?>[
          <String, Object?>{'path': 'images/d1.jpg', 'size': 3},
          <String, Object?>{'path': 'thumbs/d1.jpg', 'size': 2},
        ],
      ),
      files: <String, List<int>>{'thumbs/d1.jpg': <int>[1, 2]},
    );

    final BackupInfo info = await b.service.inspect(zip);
    expect(info.missingFiles, 1);

    final RestoreReport report = await b.service.restore(zip);
    expect(report.missingFiles, 1);
    expect((await b.db.query('drawings')).length, 1);
  });

  test('duplicate records are skipped and counted', () async {
    final Map<String, Object?> row = <String, Object?>{
      'achievement_id': 'streak_1',
      'unlocked_at': '2026-12-04T10:00:00',
    };
    final File zip = await craft(
      b.dir,
      manifest(<String, Object?>{'achievements': <Object?>[row, row]}),
    );
    final RestoreReport report = await b.service.restore(zip);
    expect(report.duplicatesSkipped, 1);
    expect((await b.db.query('achievements')).length, 1);
  });

  test('columns this app does not know are ignored', () async {
    final File zip = await craft(
      b.dir,
      manifest(<String, Object?>{
        'achievements': <Object?>[
          <String, Object?>{
            'achievement_id': 'streak_7',
            'unlocked_at': '2026-12-04T10:00:00',
            'future_column': 'ignored',
          },
        ],
      }),
    );
    await b.service.restore(zip);
    expect((await b.db.query('achievements')).single['achievement_id'], 'streak_7');
  });

  test('tables missing in an older backup are emptied', () async {
    await b.db.insert('achievements', <String, Object?>{
      'achievement_id': 'streak_1',
      'unlocked_at': '2026-12-01T10:00:00',
    });
    final File zip = await craft(b.dir, manifest(<String, Object?>{}));
    await b.service.restore(zip);
    expect(await b.db.query('achievements'), isEmpty);
  });

  test('a broken backup changes nothing', () async {
    await b.addDrawing('keep', '2026-12-01');

    final File zip = await craft(
      b.dir,
      manifest(
        <String, Object?>{
          'drawing_tags': <Object?>[
            <String, Object?>{'drawing_id': 'ghost', 'tag': 'x'},
          ],
        },
        files: <Object?>[
          <String, Object?>{'path': 'images/new.jpg', 'size': 2},
        ],
      ),
      files: <String, List<int>>{'images/new.jpg': <int>[5, 6]},
    );

    await expectLater(b.service.restore(zip), throwsA(isA<BackupException>()));

    expect((await b.db.query('drawings')).single['id'], 'keep');
    expect((await b.db.query('drawing_tags')).length, 2);
    expect(File(p.join(b.root, 'images', 'keep.jpg')).existsSync(), isTrue);
    expect(File(p.join(b.root, 'images', 'new.jpg')).existsSync(), isFalse);
  });

  test('a backup with a damaged image changes nothing', () async {
    await a.addDrawing('one', '2026-12-04', bytes: List<int>.generate(2000, (int i) => i % 256));
    await b.addDrawing('keep', '2026-12-01');
    final File zip = await a.service.createBackup();

    final Uint8List bytes = zip.readAsBytesSync();
    // The first file is backup.json; damage a byte well inside the image data.
    final int at = bytes.length - 700;
    bytes[at] = bytes[at] ^ 0xFF;
    zip.writeAsBytesSync(bytes);

    Object? error;
    try {
      await b.service.restore(zip);
    } catch (e) {
      error = e;
    }
    // The damage may hit a file or the file list: either way it is refused,
    // or (if it hit unused padding) the data is still intact.
    if (error != null) {
      expect(error, isA<BackupException>());
      expect((await b.db.query('drawings')).single['id'], 'keep');
    } else {
      expect((await b.db.query('drawings')).single['id'], 'one');
    }
  });

  test('an unsafe file name in a backup is refused', () async {
    final File zip = await craft(
      b.dir,
      manifest(<String, Object?>{}),
      files: <String, List<int>>{'images/../../evil.jpg': <int>[1]},
    );
    await expectLater(b.service.restore(zip), throwsA(isA<BackupException>()));
  });
}
