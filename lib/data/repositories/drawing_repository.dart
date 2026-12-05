import 'package:sqflite/sqflite.dart';

import '../../domain/models/drawing.dart';

typedef DatabaseProvider = Future<Database> Function();

/// All database work for drawings. Every change that touches more than one
/// table runs inside ONE transaction, so a crash can never leave half data.
class DrawingRepository {
  DrawingRepository(this._dbProvider);

  final DatabaseProvider _dbProvider;

  Future<void> insertDrawing(Drawing drawing) async {
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      await txn.insert(
        'drawings',
        drawing.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      await _replaceTags(txn, drawing.id, drawing.tags);
      await _replaceSkills(txn, drawing.id, drawing.skills);
      await _syncActivity(txn, drawing.activityDate);
    });
  }

  /// Updates the details of a drawing. The image files are never changed here.
  Future<void> updateDrawing(Drawing drawing) async {
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'drawings',
        columns: <String>['activity_date'],
        where: 'id = ?',
        whereArgs: <Object?>[drawing.id],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('This drawing no longer exists.');
      }
      final String oldDate = rows.first['activity_date'] as String;

      await txn.update(
        'drawings',
        <String, Object?>{
          'title': drawing.title,
          'notes': drawing.notes,
          'category': drawing.category,
          'duration_minutes': drawing.durationMinutes,
          'activity_date': drawing.activityDate,
          'is_favorite': drawing.isFavorite ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: <Object?>[drawing.id],
      );
      await _replaceTags(txn, drawing.id, drawing.tags);
      await _replaceSkills(txn, drawing.id, drawing.skills);

      await _syncActivity(txn, drawing.activityDate);
      if (oldDate != drawing.activityDate) {
        await _syncActivity(txn, oldDate);
      }
    });
  }

  /// Deletes one drawing and returns it, so the caller can delete its files.
  Future<Drawing?> deleteDrawing(String id) async {
    final Database db = await _dbProvider();
    Drawing? removed;
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'drawings',
        where: 'id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final Drawing drawing = Drawing.fromRow(rows.first);
      removed = drawing;
      await txn.delete('drawings', where: 'id = ?', whereArgs: <Object?>[id]);
      await _syncActivity(txn, drawing.activityDate);
    });
    return removed;
  }

  Future<Drawing?> getById(String id) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawings',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final List<Map<String, Object?>> tagRows = await db.query(
      'drawing_tags',
      columns: <String>['tag'],
      where: 'drawing_id = ?',
      whereArgs: <Object?>[id],
      orderBy: 'tag ASC',
    );
    final List<Map<String, Object?>> skillRows = await db.query(
      'drawing_skills',
      columns: <String>['skill_id'],
      where: 'drawing_id = ?',
      whereArgs: <Object?>[id],
      orderBy: 'skill_id ASC',
    );
    return Drawing.fromRow(
      rows.first,
      tags: tagRows.map((Map<String, Object?> r) => r['tag'] as String).toList(),
      skills: skillRows
          .map((Map<String, Object?> r) => r['skill_id'] as String)
          .toList(),
    );
  }

  /// One page of drawings (without tags and skills, to stay fast).
  Future<List<Drawing>> getPage({
    required DrawingFilter filter,
    required int limit,
    required int offset,
  }) async {
    final Database db = await _dbProvider();
    final List<String> where = <String>[];
    final List<Object?> args = <Object?>[];
    _applyFilter(filter, where, args);

    final String whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final String direction = filter.newestFirst ? 'DESC' : 'ASC';

    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT d.* FROM drawings d $whereSql '
      'ORDER BY d.activity_date $direction, d.created_at $direction, '
      'd.id $direction LIMIT ? OFFSET ?',
      <Object?>[...args, limit, offset],
    );
    return rows
        .map((Map<String, Object?> row) => Drawing.fromRow(row))
        .toList();
  }

  /// All drawings made on one calendar date.
  Future<List<Drawing>> getByDate(String date) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawings',
      where: 'activity_date = ?',
      whereArgs: <Object?>[date],
      orderBy: 'created_at DESC, id DESC',
    );
    return rows
        .map((Map<String, Object?> row) => Drawing.fromRow(row))
        .toList();
  }

  Future<List<String>> topTags({int limit = 50}) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT tag, COUNT(*) AS c FROM drawing_tags '
      'GROUP BY tag ORDER BY c DESC, tag ASC LIMIT ?',
      <Object?>[limit],
    );
    return rows.map((Map<String, Object?> r) => r['tag'] as String).toList();
  }

  Future<int> countDrawings() async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows =
        await db.rawQuery('SELECT COUNT(*) FROM drawings');
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  void _applyFilter(
    DrawingFilter filter,
    List<String> where,
    List<Object?> args,
  ) {
    if (filter.category != null) {
      where.add('d.category = ?');
      args.add(filter.category);
    }
    if (filter.tag != null) {
      where.add(
        'EXISTS (SELECT 1 FROM drawing_tags t '
        'WHERE t.drawing_id = d.id AND t.tag = ?)',
      );
      args.add(filter.tag);
    }
    if (filter.favoritesOnly) {
      where.add('d.is_favorite = 1');
    }
    if (filter.activityDate != null) {
      where.add('d.activity_date = ?');
      args.add(filter.activityDate);
    }
    final String query = filter.search.trim();
    if (query.isNotEmpty) {
      final String like = '%${_escapeLike(query)}%';
      where.add(
        "(d.title LIKE ? ESCAPE '\\' OR d.notes LIKE ? ESCAPE '\\' OR "
        'EXISTS (SELECT 1 FROM drawing_tags t WHERE t.drawing_id = d.id '
        "AND t.tag LIKE ? ESCAPE '\\'))",
      );
      args.addAll(<Object?>[like, like, like]);
    }
  }

  /// Makes % and _ behave as normal characters in a search.
  String _escapeLike(String input) {
    return input
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
  }

  Future<void> _replaceTags(
    Transaction txn,
    String drawingId,
    List<String> tags,
  ) async {
    await txn.delete(
      'drawing_tags',
      where: 'drawing_id = ?',
      whereArgs: <Object?>[drawingId],
    );
    for (final String tag in tags) {
      await txn.insert(
        'drawing_tags',
        <String, Object?>{'drawing_id': drawingId, 'tag': tag},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> _replaceSkills(
    Transaction txn,
    String drawingId,
    List<String> skills,
  ) async {
    await txn.delete(
      'drawing_skills',
      where: 'drawing_id = ?',
      whereArgs: <Object?>[drawingId],
    );
    for (final String skill in skills) {
      await txn.insert(
        'drawing_skills',
        <String, Object?>{'drawing_id': drawingId, 'skill_id': skill},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  /// Keeps drawing_activities correct for one date:
  /// - at least one drawing on that date -> exactly one activity row
  /// - no drawing left -> no activity row
  Future<void> _syncActivity(Transaction txn, String date) async {
    final List<Map<String, Object?>> rows = await txn.rawQuery(
      'SELECT COUNT(*) FROM drawings WHERE activity_date = ?',
      <Object?>[date],
    );
    final int count = Sqflite.firstIntValue(rows) ?? 0;
    if (count > 0) {
      await txn.insert(
        'drawing_activities',
        <String, Object?>{
          'activity_date': date,
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await txn.delete(
        'drawing_activities',
        where: 'activity_date = ?',
        whereArgs: <Object?>[date],
      );
    }
  }
}
