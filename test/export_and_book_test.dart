import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/annual_repository.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/memories_repository.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sketch_habit/services/annual_book_builder.dart';
import 'package:sketch_habit/services/export_service.dart';
import 'package:sketch_habit/services/image_storage_service.dart';
import 'package:sketch_habit/services/zip_io.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late Database db;
  late ImageStorageService storage;
  late DrawingRepository drawings;
  late ExportService export;
  late AnnualRepository annual;

  Future<void> add(String id, String date, {bool favorite = false, bool withImage = true, String title = ''}) async {
    if (withImage) {
      final File f = File(p.join(dir.path, 'root', 'images', '$id.jpg'))
        ..writeAsBytesSync(img.encodeJpg(img.Image(width: 60, height: 40)));
      expect(f.existsSync(), isTrue);
    }
    await drawings.insertDrawing(
      Drawing(
        id: id,
        title: title,
        imagePath: 'images/$id.jpg',
        thumbnailPath: null,
        isCompressed: false,
        createdAt: '${date}T10:00:00',
        activityDate: date,
        durationMinutes: 30,
        category: 'portrait',
        notes: 'a, "b"',
        isFavorite: favorite,
        tags: <String>['t1'],
      ),
    );
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('export_test_');
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: latestSchemaVersion,
        singleInstance: false,
        onConfigure: AppDatabase.configure,
        onCreate: AppDatabase.create,
        onUpgrade: AppDatabase.upgrade,
      ),
    );
    storage = ImageStorageService(
      rootProvider: () async => Directory(p.join(dir.path, 'root')),
      useIsolate: false,
    );
    await storage.init();
    drawings = DrawingRepository(() async => db);
    export = ExportService(
      dbProvider: () async => db,
      storage: storage,
      tempDir: () async => Directory(p.join(dir.path, 'out')),
    );
    annual = AnnualRepository(
      () async => db,
      MemoriesRepository(() async => db, now: () => DateTime(2026, 12, 31, 12)),
    );
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('CSV fields are quoted when needed', () {
    expect(csvField('plain'), 'plain');
    expect(csvField('a,b'), '"a,b"');
    expect(csvField('say "hi"'), '"say ""hi"""');
    expect(csvField('two\nlines'), '"two\nlines"');
    expect(csvField(null), '');
    expect(csvRow(<Object?>['a', 1, null]), 'a,1,');
  });

  test('the whole sketchbook is exported with a CSV', () async {
    await add('a', '2026-12-01', title: 'First');
    await add('b', '2026-12-02');
    final File zip = await export.exportDrawings();

    final ZipReader r = await ZipReader.open(zip);
    final List<String> names = r.entries.map((e) => e.name).toList();
    expect(names, contains('drawings.csv'));
    expect(names.where((n) => n.startsWith('images/')).length, 2);

    final String csv = String.fromCharCodes(await r.readBytes(r.find('drawings.csv')!));
    expect(csv.split('\n').first, startsWith('id,title,date'));
    expect(csv, contains('First'));
    expect(csv, contains('"a, ""b"""'));
    expect(csv, contains('t1'));
  });

  test('only the chosen drawings are exported', () async {
    await add('a', '2026-12-01');
    await add('b', '2026-12-02');
    final File zip = await export.exportDrawings(drawingIds: <String>['b']);
    final ZipReader r = await ZipReader.open(zip);
    expect(r.entries.where((e) => e.name.startsWith('images/')).length, 1);
    expect(r.entries.map((e) => e.name), contains('drawings.csv'));
  });

  test('exporting nothing is refused', () async {
    await expectLater(export.exportDrawings(drawingIds: <String>[]), throwsA(isA<ArgumentError>()));
  });

  test('a missing image is noted in the CSV, not a crash', () async {
    await add('gone', '2026-12-01', withImage: false);
    final ZipReader r = await ZipReader.open(await export.exportDrawings());
    final String csv = String.fromCharCodes(await r.readBytes(r.find('drawings.csv')!));
    expect(csv, contains('(image missing)'));
  });

  test('activity statistics: one line per drawing day', () async {
    await add('a', '2026-12-01');
    await add('b', '2026-12-01');
    await add('c', '2026-12-03');
    final File csv = await export.exportStatistics();
    final List<String> lines = csv.readAsStringSync().trim().split('\n');
    expect(lines.first, 'date,drawings,drawing_minutes,sessions,session_minutes');
    expect(lines.length, 3);
    expect(lines[1], startsWith('2026-12-01,2,60,'));
    expect(lines[2], startsWith('2026-12-03,1,30,'));
  });

  group('annual book', () {
    test('the years that have drawings', () async {
      await add('a', '2025-05-01');
      await add('b', '2026-12-01');
      expect(await annual.years(), <int>[2026, 2025]);
    });

    test('favorites: suggested from the hearts, then chosen by the user', () async {
      await add('a', '2026-01-01', favorite: true);
      await add('b', '2026-02-01');
      await add('c', '2026-03-01', favorite: true);
      expect((await annual.favorites(2026)).map((d) => d.id).toList(), <String>['a', 'c']);

      await annual.saveFavorites(2026, <String>['b', 'a']);
      expect((await annual.favorites(2026)).map((d) => d.id).toList(), <String>['b', 'a']);
    });

    test('the numbers of the year', () async {
      await add('a', '2026-01-01');
      await add('b', '2026-01-02');
      await add('c', '2026-03-05');
      await add('old', '2025-12-31');
      final AnnualData data = await annual.load(2026, today: '2026-12-31');
      expect(data.drawings, 3);
      expect(data.drawingDays, 3);
      expect(data.longestStreak, 2);
      expect(data.months.length, 2);
      expect(data.firstDrawing!.id, 'a');
      expect(data.pairLatest!.id, 'c');
    });

    test('the PDF is created, also with a missing image', () async {
      await add('a', '2026-01-01', favorite: true, title: 'Caf\u00e9 \u0633\u0644\u0627\u0645');
      await add('b', '2026-02-01', withImage: false);
      await add('c', '2026-03-05');
      final AnnualData data = await annual.load(2026, today: '2026-12-31');

      final AnnualBookBuilder builder = AnnualBookBuilder(storage: storage, useIsolate: false);
      final File pdf = await builder.buildAnnualBook(data, Directory(p.join(dir.path, 'pdf')));
      final List<int> bytes = pdf.readAsBytesSync();
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(1500));

      final File recap = await builder.buildRecap(data.months.first, Directory(p.join(dir.path, 'pdf')));
      expect(String.fromCharCodes(recap.readAsBytesSync().take(5)), '%PDF-');
    });

    test('other letters become a question mark in the PDF text', () {
      expect(latin('Caf\u00e9'), 'Caf\u00e9');
      expect(latin('\u0633\u0644'), '??');
    });
  });
}
