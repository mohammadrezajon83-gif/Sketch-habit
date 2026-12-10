import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../data/database/schema_migrations.dart';
import 'image_storage_service.dart';
import 'zip_io.dart';

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What is inside a backup file (read before anything is changed).
class BackupInfo {
  const BackupInfo({
    required this.createdAt,
    required this.schemaVersion,
    required this.drawings,
    required this.totalRows,
    required this.files,
    required this.missingFiles,
  });

  final String createdAt;
  final int schemaVersion;
  final int drawings;
  final int totalRows;
  final int files;

  /// Images the backup lists but does not contain. They will show as
  /// "image not found" after the restore.
  final int missingFiles;
}

class RestoreReport {
  const RestoreReport({
    required this.rows,
    required this.files,
    required this.missingFiles,
    required this.duplicatesSkipped,
  });

  final int rows;
  final int files;
  final int missingFiles;
  final int duplicatesSkipped;
}

const String backupFormat = 'sketch_habit_backup';
const int backupFormatVersion = 1;

/// Backup and restore. A backup is ONE ZIP file with:
/// - backup.json: every table of the database (drawings, activity, streaks,
///   freezes, rest days, achievements, challenges, mood notes, recaps, ...)
/// - images/ and thumbs/: the original photos and their thumbnails
/// It never needs the internet or any account.
class BackupService {
  BackupService({
    required this.dbProvider,
    required this.storage,
    required this.tempDir,
    this.appVersion = '0.8.0',
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Future<Database> Function() dbProvider;
  final ImageStorageService storage;
  final Future<Directory> Function() tempDir;
  final String appVersion;
  final DateTime Function() _now;

  // ------------------------------------------------------------- create

  Future<File> createBackup() async {
    final Database db = await dbProvider();
    final String root = await storage.rootDirectoryPath();

    final Map<String, Object?> tables = <String, Object?>{};
    for (final String table in await _tableNames(db)) {
      tables[table] = await db.query(table);
    }

    // Image files that belong to drawings.
    final List<Map<String, Object?>> drawingRows =
        await db.query('drawings', columns: <String>['image_path', 'thumbnail_path']);
    final Set<String> wanted = <String>{};
    for (final Map<String, Object?> r in drawingRows) {
      for (final String key in <String>['image_path', 'thumbnail_path']) {
        final Object? v = r[key];
        if (v is String && v.isNotEmpty) wanted.add(v);
      }
    }
    final List<Map<String, Object?>> files = <Map<String, Object?>>[];
    final List<String> present = <String>[];
    for (final String rel in wanted) {
      if (!isSafeEntryName(rel)) continue;
      final File f = File(p.join(root, rel));
      if (await f.exists()) {
        files.add(<String, Object?>{'path': rel, 'size': await f.length()});
        present.add(rel);
      }
    }

    final DateTime now = _now();
    final Map<String, Object?> manifest = <String, Object?>{
      'format': backupFormat,
      'formatVersion': backupFormatVersion,
      'appVersion': appVersion,
      'schemaVersion': await db.getVersion(),
      'createdAt': now.toIso8601String(),
      'tables': tables,
      'files': files,
    };

    final Directory dir = await tempDir();
    await dir.create(recursive: true);
    final String stamp = '${now.year}${_two(now.month)}${_two(now.day)}_'
        '${_two(now.hour)}${_two(now.minute)}';
    final File out = File(p.join(dir.path, 'sketch_habit_backup_$stamp.zip'));

    final ZipWriter writer = await ZipWriter.create(out);
    try {
      await writer.addBytes('backup.json', utf8.encode(jsonEncode(manifest)));
      for (final String rel in present) {
        await writer.addFile(rel, File(p.join(root, rel)));
      }
    } catch (_) {
      await writer.close();
      if (await out.exists()) await out.delete();
      rethrow;
    }
    await writer.close();
    return out;
  }

  // ------------------------------------------------------------ inspect

  /// Checks a backup file WITHOUT changing anything.
  Future<BackupInfo> inspect(File zip) async {
    final ZipReader reader = await _open(zip);
    final Map<String, Object?> manifest = await _readManifest(reader);
    return _info(reader, manifest);
  }

  Future<ZipReader> _open(File zip) async {
    try {
      return await ZipReader.open(zip);
    } on ZipException catch (e) {
      throw BackupException(e.message);
    }
  }

  Future<Map<String, Object?>> _readManifest(ZipReader reader) async {
    final ZipEntryInfo? entry = reader.find('backup.json');
    if (entry == null) {
      throw const BackupException('This is not a Sketch Habit backup.');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(await reader.readBytes(entry)));
    } on ZipException catch (e) {
      throw BackupException(e.message);
    } on FormatException {
      throw const BackupException('The backup list is damaged.');
    }
    if (decoded is! Map<String, Object?>) {
      throw const BackupException('The backup list is damaged.');
    }
    if (decoded['format'] != backupFormat) {
      throw const BackupException('This is not a Sketch Habit backup.');
    }
    final Object? formatVersion = decoded['formatVersion'];
    if (formatVersion is! int || formatVersion > backupFormatVersion) {
      throw const BackupException(
        'This backup was made by a newer version of the app. Update the app first.',
      );
    }
    final Object? schema = decoded['schemaVersion'];
    if (schema is! int || schema > latestSchemaVersion) {
      throw const BackupException(
        'This backup was made by a newer version of the app. Update the app first.',
      );
    }
    if (decoded['tables'] is! Map) {
      throw const BackupException('The backup list is damaged.');
    }
    return decoded;
  }

  BackupInfo _info(ZipReader reader, Map<String, Object?> manifest) {
    final Map<Object?, Object?> tables = manifest['tables']! as Map<Object?, Object?>;
    int rows = 0;
    tables.forEach((Object? _, Object? value) {
      if (value is List) rows += value.length;
    });
    final Object? drawings = tables['drawings'];

    int listed = 0;
    int missing = 0;
    final Object? files = manifest['files'];
    if (files is List) {
      for (final Object? f in files) {
        if (f is! Map) continue;
        listed += 1;
        final Object? name = f['path'];
        final ZipEntryInfo? entry = name is String ? reader.find(name) : null;
        if (entry == null || (f['size'] is int && entry.size != f['size'])) {
          missing += 1;
        }
      }
    }
    return BackupInfo(
      createdAt: (manifest['createdAt'] as String?) ?? '',
      schemaVersion: manifest['schemaVersion']! as int,
      drawings: drawings is List ? drawings.length : 0,
      totalRows: rows,
      files: listed,
      missingFiles: missing,
    );
  }

  // ------------------------------------------------------------ restore

  /// Replaces ALL data on this phone with the backup. If anything goes wrong,
  /// the database is rolled back and nothing is changed.
  Future<RestoreReport> restore(File zip) async {
    final ZipReader reader = await _open(zip);
    final Map<String, Object?> manifest = await _readManifest(reader);
    final BackupInfo info = _info(reader, manifest);
    final Database db = await dbProvider();
    final String root = await storage.rootDirectoryPath();

    final List<File> added = <File>[];
    int fileCount = 0;
    int rows = 0;
    int duplicates = 0;
    try {
      // 1. Put the images in place (new files only, nothing is overwritten
      //    unless it is different).
      for (final ZipEntryInfo e in reader.entries) {
        if (e.isDirectory) continue;
        if (!(e.name.startsWith('images/') || e.name.startsWith('thumbs/'))) continue;
        if (!isSafeEntryName(e.name)) {
          throw const BackupException('The backup contains an unsafe file name.');
        }
        final File target = File(p.join(root, e.name));
        if (await target.exists() && await target.length() == e.size) {
          fileCount += 1;
          continue;
        }
        await target.parent.create(recursive: true);
        final File part = File('${target.path}.part');
        try {
          await reader.extractTo(e, part);
          await part.rename(target.path);
        } catch (_) {
          if (await part.exists()) await part.delete();
          rethrow;
        }
        added.add(target);
        fileCount += 1;
      }

      // 2. Replace the database in ONE transaction.
      final Map<Object?, Object?> tables = manifest['tables']! as Map<Object?, Object?>;
      await db.transaction((Transaction txn) async {
        // Links between tables are checked at the end, once all rows exist.
        await txn.execute('PRAGMA defer_foreign_keys = ON');
        final List<String> local = await _tableNames(txn);
        for (final String table in local) {
          await txn.delete(table);
        }
        for (final String table in local) {
          final Object? raw = tables[table];
          if (raw is! List) continue;
          final List<Map<String, Object?>> info = await _columnInfo(txn, table);
          final Set<String> columns =
              info.map((Map<String, Object?> c) => c['name']! as String).toSet();
          final List<String> keys = (info
                  .where((Map<String, Object?> c) => ((c['pk'] as int?) ?? 0) > 0)
                  .toList()
                ..sort((Map<String, Object?> a, Map<String, Object?> b) =>
                    (a['pk']! as int).compareTo(b['pk']! as int)))
              .map((Map<String, Object?> c) => c['name']! as String)
              .toList();

          final Set<String> seen = <String>{};
          for (final Object? item in raw) {
            if (item is! Map) {
              throw const BackupException('The backup list is damaged.');
            }
            final Map<String, Object?> data = <String, Object?>{
              for (final MapEntry<Object?, Object?> kv in item.entries)
                if (kv.key is String && columns.contains(kv.key))
                  kv.key! as String: kv.value,
            };
            if (keys.isNotEmpty) {
              final String key = keys.map((String k) => '${data[k]}').join('\u0001');
              if (!seen.add(key)) {
                duplicates += 1;
                continue;
              }
            }
            await txn.insert(table, data, conflictAlgorithm: ConflictAlgorithm.abort);
            rows += 1;
          }
        }
        // Every link between records must lead somewhere. If not, the whole
        // restore is cancelled and nothing is changed.
        final List<Map<String, Object?>> broken =
            await txn.rawQuery('PRAGMA foreign_key_check');
        if (broken.isNotEmpty) {
          throw const BackupException(
            'This backup is inconsistent: some records point to data that is not in it.',
          );
        }
      });
    } catch (e) {
      for (final File f in added) {
        try {
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
      if (e is BackupException) rethrow;
      if (e is ZipException) throw BackupException(e.message);
      throw BackupException(
        'The backup could not be restored. Nothing on this phone was changed. ($e)',
      );
    }

    await _removeOrphans(db, root);
    return RestoreReport(
      rows: rows,
      files: fileCount,
      missingFiles: info.missingFiles,
      duplicatesSkipped: duplicates,
    );
  }

  /// Deletes image files that no drawing uses any more (old data that was
  /// replaced by the restore).
  Future<void> _removeOrphans(Database db, String root) async {
    try {
      final List<Map<String, Object?>> rows = await db.query(
        'drawings',
        columns: <String>['image_path', 'thumbnail_path'],
      );
      final Set<String> used = <String>{};
      for (final Map<String, Object?> r in rows) {
        for (final String key in <String>['image_path', 'thumbnail_path']) {
          final Object? v = r[key];
          if (v is String) used.add(v);
        }
      }
      for (final String folder in <String>['images', 'thumbs']) {
        final Directory dir = Directory(p.join(root, folder));
        if (!await dir.exists()) continue;
        await for (final FileSystemEntity f in dir.list()) {
          if (f is! File) continue;
          final String rel = '$folder/${p.basename(f.path)}';
          if (!used.contains(rel)) {
            try {
              await f.delete();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
  }

  Future<List<String>> _tableNames(DatabaseExecutor ex) async {
    final List<Map<String, Object?>> rows = await ex.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata' ORDER BY name",
    );
    return rows.map((Map<String, Object?> r) => r['name']! as String).toList();
  }

  Future<List<Map<String, Object?>>> _columnInfo(DatabaseExecutor ex, String table) {
    return ex.rawQuery('PRAGMA table_info("$table")');
  }

  String _two(int n) => n.toString().padLeft(2, '0');
}
