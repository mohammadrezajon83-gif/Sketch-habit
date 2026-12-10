import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'image_storage_service.dart';
import 'zip_io.dart';

/// Quote a value for a CSV file.
String csvField(Object? value) {
  final String text = value == null ? '' : '$value';
  if (text.contains(',') || text.contains('"') || text.contains('\n') || text.contains('\r')) {
    return '"${text.replaceAll('"', '""')}"';
  }
  return text;
}

String csvRow(List<Object?> values) => values.map(csvField).join(',');

/// Exports your data in files you can read anywhere.
class ExportService {
  ExportService({
    required this.dbProvider,
    required this.storage,
    required this.tempDir,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Future<Database> Function() dbProvider;
  final ImageStorageService storage;
  final Future<Directory> Function() tempDir;
  final DateTime Function() _now;

  String _stamp() {
    final DateTime n = _now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}';
  }

  Future<File> _newFile(String name) async {
    final Directory dir = await tempDir();
    await dir.create(recursive: true);
    return File(p.join(dir.path, name));
  }

  /// The whole sketchbook, or only the chosen drawings: the original images
  /// and a drawings.csv with their details.
  Future<File> exportDrawings({List<String>? drawingIds}) async {
    final Database db = await dbProvider();
    final String root = await storage.rootDirectoryPath();

    String where = '';
    List<Object?> args = <Object?>[];
    if (drawingIds != null) {
      if (drawingIds.isEmpty) throw ArgumentError('No drawings were chosen.');
      where = 'WHERE d.id IN (${List<String>.filled(drawingIds.length, '?').join(',')})';
      args = drawingIds;
    }
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT d.*, '
      "(SELECT GROUP_CONCAT(tag, ' ') FROM drawing_tags t WHERE t.drawing_id = d.id) AS tags, "
      "(SELECT GROUP_CONCAT(skill_id, ' ') FROM drawing_skills s WHERE s.drawing_id = d.id) AS skills "
      'FROM drawings d $where ORDER BY d.activity_date ASC, d.created_at ASC',
      args,
    );

    final StringBuffer csv = StringBuffer()
      ..writeln(csvRow(<Object?>[
        'id',
        'title',
        'date',
        'category',
        'duration_minutes',
        'favorite',
        'tags',
        'skills',
        'notes',
        'image_file',
      ]));

    final File out = await _newFile(
      '${drawingIds == null ? 'sketchbook' : 'selected_drawings'}_${_stamp()}.zip',
    );
    final ZipWriter writer = await ZipWriter.create(out);
    try {
      for (final Map<String, Object?> r in rows) {
        final String rel = r['image_path']! as String;
        final File source = File(p.join(root, rel));
        String? exported;
        if (await source.exists()) {
          final String ext = p.extension(rel);
          exported = 'images/${r['activity_date']}_${r['id']}$ext';
          await writer.addFile(exported, source);
        }
        csv.writeln(csvRow(<Object?>[
          r['id'],
          r['title'],
          r['activity_date'],
          r['category'],
          r['duration_minutes'],
          (r['is_favorite'] as int?) == 1 ? 'yes' : 'no',
          r['tags'],
          r['skills'],
          r['notes'],
          exported ?? '(image missing)',
        ]));
      }
      await writer.addBytes('drawings.csv', utf8.encode(csv.toString()));
    } catch (_) {
      await writer.close();
      if (await out.exists()) await out.delete();
      rethrow;
    }
    await writer.close();
    return out;
  }

  /// One line per drawing day: drawings, time and sessions.
  Future<File> exportStatistics() async {
    final Database db = await dbProvider();
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT a.activity_date AS date, '
      '(SELECT COUNT(*) FROM drawings d WHERE d.activity_date = a.activity_date) AS drawings, '
      '(SELECT COALESCE(SUM(duration_minutes), 0) FROM drawings d '
      ' WHERE d.activity_date = a.activity_date AND d.session_id IS NULL) AS drawing_minutes, '
      '(SELECT COUNT(*) FROM drawing_sessions s '
      " WHERE s.activity_date = a.activity_date AND s.status = 'finished') AS sessions, "
      '(SELECT COALESCE(SUM(duration_seconds), 0) / 60.0 FROM drawing_sessions s '
      " WHERE s.activity_date = a.activity_date AND s.status = 'finished') AS session_minutes "
      'FROM drawing_activities a ORDER BY a.activity_date ASC',
    );
    final StringBuffer csv = StringBuffer()
      ..writeln(csvRow(<Object?>[
        'date',
        'drawings',
        'drawing_minutes',
        'sessions',
        'session_minutes',
      ]));
    for (final Map<String, Object?> r in rows) {
      csv.writeln(csvRow(<Object?>[
        r['date'],
        r['drawings'],
        r['drawing_minutes'],
        r['sessions'],
        ((r['session_minutes'] as num?) ?? 0).toStringAsFixed(1),
      ]));
    }
    final File out = await _newFile('activity_statistics_${_stamp()}.csv');
    await out.writeAsString(csv.toString(), flush: true);
    return out;
  }

}
