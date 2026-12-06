import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/id_utils.dart';
import '../../domain/models/drawing.dart';
import '../../domain/sessions/drawing_session.dart';
import 'drawing_repository.dart';

enum SessionError { alreadyActive, notActive, notRunning, notPaused, notFound }

class SessionException implements Exception {
  const SessionException(this.error);

  final SessionError error;

  @override
  String toString() => 'SessionException($error)';
}

/// The drawing timer, stored in the database.
///
/// Only the START time, the pause time and the total paused seconds are
/// stored. Elapsed time is always calculated from them.
class SessionRepository {
  SessionRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  Future<DrawingSession?> getActive() async {
    final Database db = await _dbProvider();
    final Map<String, Object?>? row = await _activeRow(db);
    return row == null ? null : DrawingSession.fromRow(row);
  }

  Future<DrawingSession?> getById(String id) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawing_sessions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : DrawingSession.fromRow(rows.first);
  }

  /// Starts a session. Only one session can be active at a time.
  Future<DrawingSession> start({int? goalSeconds}) async {
    final Database db = await _dbProvider();
    final DateTime now = _now();
    final String id = generateId();
    await db.transaction((Transaction txn) async {
      if (await _activeRow(txn) != null) {
        throw const SessionException(SessionError.alreadyActive);
      }
      await txn.insert(
        'drawing_sessions',
        <String, Object?>{
          'id': id,
          'activity_date': todayKey(now),
          'started_at': now.toIso8601String(),
          'status': 'running',
          'paused_total_seconds': 0,
          'duration_seconds': 0,
          'goal_seconds': goalSeconds,
          'notes': '',
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
    return (await getById(id))!;
  }

  Future<DrawingSession> pause() async {
    final Database db = await _dbProvider();
    final DateTime now = _now();
    late String id;
    await db.transaction((Transaction txn) async {
      final Map<String, Object?>? row = await _activeRow(txn);
      if (row == null) throw const SessionException(SessionError.notActive);
      final DrawingSession session = DrawingSession.fromRow(row);
      if (session.status != SessionStatus.running) {
        throw const SessionException(SessionError.notRunning);
      }
      id = session.id;
      await txn.update(
        'drawing_sessions',
        <String, Object?>{
          'status': 'paused',
          'paused_at': now.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
    return (await getById(id))!;
  }

  Future<DrawingSession> resume() async {
    final Database db = await _dbProvider();
    final DateTime now = _now();
    late String id;
    await db.transaction((Transaction txn) async {
      final Map<String, Object?>? row = await _activeRow(txn);
      if (row == null) throw const SessionException(SessionError.notActive);
      final DrawingSession session = DrawingSession.fromRow(row);
      final DateTime? pausedAt = session.pausedAt;
      if (session.status != SessionStatus.paused || pausedAt == null) {
        throw const SessionException(SessionError.notPaused);
      }
      id = session.id;
      final int pausedFor = now.difference(pausedAt).inSeconds;
      await txn.update(
        'drawing_sessions',
        <String, Object?>{
          'status': 'running',
          'paused_at': null,
          'paused_total_seconds':
              session.pausedTotalSeconds + (pausedFor < 0 ? 0 : pausedFor),
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
    return (await getById(id))!;
  }

  /// Ends the session and saves how long it lasted.
  Future<DrawingSession> stop() async {
    final Database db = await _dbProvider();
    final DateTime now = _now();
    late String id;
    await db.transaction((Transaction txn) async {
      final Map<String, Object?>? row = await _activeRow(txn);
      if (row == null) throw const SessionException(SessionError.notActive);
      final DrawingSession session = DrawingSession.fromRow(row);
      id = session.id;
      await txn.update(
        'drawing_sessions',
        <String, Object?>{
          'status': 'finished',
          'ended_at': now.toIso8601String(),
          'paused_at': null,
          'duration_seconds': session.elapsedSecondsAt(now),
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
    return (await getById(id))!;
  }

  /// Throws the running session away (nothing is saved).
  Future<void> reset() async {
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      final Map<String, Object?>? row = await _activeRow(txn);
      if (row == null) return;
      await txn.delete(
        'drawing_sessions',
        where: 'id = ?',
        whereArgs: <Object?>[row['id']],
      );
    });
  }

  /// Saves the length (corrected by the user if needed) and the notes.
  Future<void> saveSummary(
    String id, {
    required int durationSeconds,
    required String notes,
  }) async {
    final Database db = await _dbProvider();
    final int rows = await db.update(
      'drawing_sessions',
      <String, Object?>{
        'duration_seconds': durationSeconds < 0 ? 0 : durationSeconds,
        'notes': notes,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (rows == 0) throw const SessionException(SessionError.notFound);
  }

  /// Makes exactly [drawingIds] the drawings of this session.
  Future<void> attachDrawings(String sessionId, List<String> drawingIds) async {
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      if (drawingIds.isEmpty) {
        await txn.rawUpdate(
          'UPDATE drawings SET session_id = NULL WHERE session_id = ?',
          <Object?>[sessionId],
        );
        return;
      }
      final String marks = List<String>.filled(drawingIds.length, '?').join(',');
      await txn.rawUpdate(
        'UPDATE drawings SET session_id = NULL '
        'WHERE session_id = ? AND id NOT IN ($marks)',
        <Object?>[sessionId, ...drawingIds],
      );
      await txn.rawUpdate(
        'UPDATE drawings SET session_id = ? WHERE id IN ($marks)',
        <Object?>[sessionId, ...drawingIds],
      );
    });
  }

  Future<List<Drawing>> getDrawings(String sessionId) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawings',
      where: 'session_id = ?',
      whereArgs: <Object?>[sessionId],
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map((Map<String, Object?> r) => Drawing.fromRow(r)).toList();
  }

  Future<Map<String, Object?>?> _activeRow(DatabaseExecutor ex) async {
    final List<Map<String, Object?>> rows = await ex.query(
      'drawing_sessions',
      where: "status IN ('running', 'paused')",
      orderBy: 'started_at DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }
}
