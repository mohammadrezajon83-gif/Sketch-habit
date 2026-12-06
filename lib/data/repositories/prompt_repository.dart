import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/id_utils.dart';
import '../../domain/models/drawing.dart';
import '../../domain/prompts/builtin_prompts.dart';
import '../../domain/prompts/prompt.dart';
import 'drawing_repository.dart';
import 'settings_repository.dart';

/// Built-in and custom drawing prompts, all stored on the phone.
class PromptRepository {
  PromptRepository(this._dbProvider, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DatabaseProvider _dbProvider;
  final DateTime Function() _now;

  /// Puts every built-in prompt in the database. Safe to call on every
  /// start: prompts that already exist keep their saved/completed state, and
  /// prompts added by a later app version are added.
  Future<void> seedBuiltins() async {
    final Database db = await _dbProvider();
    final String created = _now().toIso8601String();
    await db.transaction((Transaction txn) async {
      final Batch batch = txn.batch();
      for (final BuiltinPrompt p in allBuiltinPrompts()) {
        batch.insert(
          'drawing_prompts',
          <String, Object?>{
            'id': p.id,
            'text': p.text,
            'category': p.category,
            'notes': '',
            'is_custom': 0,
            'status': PromptStatus.fresh,
            'created_at': created,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<Prompt?> getById(String id) async {
    final Database db = await _dbProvider();
    return _byId(db, id);
  }

  /// The prompt of the day. It stays the same all day, also after a restart.
  Future<Prompt?> getToday({String? today}) async {
    final String todayDate = today ?? todayKey(_now());
    final Database db = await _dbProvider();
    return db.transaction((Transaction txn) async {
      final String? date =
          await SettingsStore.get(txn, SettingKeys.dailyPromptDate);
      final String? id = await SettingsStore.get(txn, SettingKeys.dailyPromptId);
      if (date == todayDate && id != null) {
        final Prompt? existing = await _byId(txn, id);
        if (existing != null) return existing;
      }
      return _pickAndStore(txn, todayDate, 0, null);
    });
  }

  /// The user does not want today's prompt: mark it skipped, pick another.
  Future<Prompt?> skipToday({String? today}) async {
    final String todayDate = today ?? todayKey(_now());
    final Database db = await _dbProvider();
    return db.transaction((Transaction txn) async {
      final String? date =
          await SettingsStore.get(txn, SettingKeys.dailyPromptDate);
      final String? id = await SettingsStore.get(txn, SettingKeys.dailyPromptId);
      int salt = 0;
      if (date == todayDate && id != null) {
        // Only a plain "new" prompt becomes "skipped". Saved and completed
        // prompts keep their state.
        await txn.rawUpdate(
          "UPDATE drawing_prompts SET status = 'skipped' "
          "WHERE id = ? AND status = 'new'",
          <Object?>[id],
        );
        salt = (int.tryParse(
                  await SettingsStore.get(txn, SettingKeys.dailyPromptSalt) ??
                      '',
                ) ??
                0) +
            1;
      }
      return _pickAndStore(txn, todayDate, salt, date == todayDate ? id : null);
    });
  }

  Future<List<Prompt>> getSaved() async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawing_prompts',
      where: 'status = ?',
      whereArgs: <Object?>[PromptStatus.saved],
      orderBy: 'category ASC, id ASC',
    );
    return rows.map((Map<String, Object?> r) => Prompt.fromRow(r)).toList();
  }

  Future<List<Prompt>> getAll({String? category, String? status}) async {
    final Database db = await _dbProvider();
    final List<String> where = <String>[];
    final List<Object?> args = <Object?>[];
    if (category != null) {
      where.add('category = ?');
      args.add(category);
    }
    if (status != null) {
      where.add('status = ?');
      args.add(status);
    }
    final List<Map<String, Object?>> rows = await db.query(
      'drawing_prompts',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'category ASC, is_custom DESC, id ASC',
    );
    return rows.map((Map<String, Object?> r) => Prompt.fromRow(r)).toList();
  }

  Future<int> countAll() async {
    final Database db = await _dbProvider();
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM drawing_prompts'),
        ) ??
        0;
  }

  /// Save for later (or remove from saved). Completed prompts are left alone.
  Future<void> setSaved(String id, bool saved) async {
    final Database db = await _dbProvider();
    if (saved) {
      await db.rawUpdate(
        "UPDATE drawing_prompts SET status = 'saved' "
        "WHERE id = ? AND status IN ('new', 'skipped')",
        <Object?>[id],
      );
    } else {
      await db.rawUpdate(
        "UPDATE drawing_prompts SET status = 'new' "
        "WHERE id = ? AND status = 'saved'",
        <Object?>[id],
      );
    }
  }

  Future<void> setCompleted(String id, bool completed) async {
    final Database db = await _dbProvider();
    await db.update(
      'drawing_prompts',
      <String, Object?>{
        'status': completed ? PromptStatus.completed : PromptStatus.fresh,
        'completed_at': completed ? _now().toIso8601String() : null,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<Prompt> createCustom({
    required String text,
    required String category,
    String notes = '',
  }) async {
    final String cleanText = text.trim();
    if (cleanText.isEmpty) {
      throw ArgumentError('A prompt needs some text.');
    }
    final Database db = await _dbProvider();
    final String id = 'custom_${generateId()}';
    await db.insert(
      'drawing_prompts',
      <String, Object?>{
        'id': id,
        'text': cleanText,
        'category': category,
        'notes': notes.trim(),
        'is_custom': 1,
        'status': PromptStatus.fresh,
        'created_at': _now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    return (await _byId(db, id))!;
  }

  /// Only the user's own prompts can be changed.
  Future<void> updateCustom(
    String id, {
    required String text,
    required String category,
    required String notes,
  }) async {
    final String cleanText = text.trim();
    if (cleanText.isEmpty) {
      throw ArgumentError('A prompt needs some text.');
    }
    final Database db = await _dbProvider();
    final int rows = await db.update(
      'drawing_prompts',
      <String, Object?>{
        'text': cleanText,
        'category': category,
        'notes': notes.trim(),
      },
      where: 'id = ? AND is_custom = 1',
      whereArgs: <Object?>[id],
    );
    if (rows == 0) throw StateError('Built-in prompts cannot be changed.');
  }

  /// Only the user's own prompts can be deleted. Drawings made for the prompt
  /// are kept (they just lose the link).
  Future<void> deleteCustom(String id) async {
    final Database db = await _dbProvider();
    final int rows = await db.delete(
      'drawing_prompts',
      where: 'id = ? AND is_custom = 1',
      whereArgs: <Object?>[id],
    );
    if (rows == 0) throw StateError('Built-in prompts cannot be deleted.');
  }

  Future<List<Drawing>> getAttachedDrawings(String promptId) async {
    final Database db = await _dbProvider();
    final List<Map<String, Object?>> rows = await db.query(
      'drawings',
      where: 'prompt_id = ?',
      whereArgs: <Object?>[promptId],
      orderBy: 'activity_date DESC, created_at DESC',
    );
    return rows.map((Map<String, Object?> r) => Drawing.fromRow(r)).toList();
  }

  /// Makes exactly [drawingIds] the drawings of this prompt.
  Future<void> attachDrawings(String promptId, List<String> drawingIds) async {
    final Database db = await _dbProvider();
    await db.transaction((Transaction txn) async {
      if (drawingIds.isEmpty) {
        await txn.rawUpdate(
          'UPDATE drawings SET prompt_id = NULL WHERE prompt_id = ?',
          <Object?>[promptId],
        );
        return;
      }
      final String marks = List<String>.filled(drawingIds.length, '?').join(',');
      await txn.rawUpdate(
        'UPDATE drawings SET prompt_id = NULL '
        'WHERE prompt_id = ? AND id NOT IN ($marks)',
        <Object?>[promptId, ...drawingIds],
      );
      await txn.rawUpdate(
        'UPDATE drawings SET prompt_id = ? WHERE id IN ($marks)',
        <Object?>[promptId, ...drawingIds],
      );
    });
  }

  Future<Prompt?> _byId(DatabaseExecutor ex, String id) async {
    final List<Map<String, Object?>> rows = await ex.query(
      'drawing_prompts',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : Prompt.fromRow(rows.first);
  }

  /// Picks the prompt of the day. Order of preference:
  /// 1. prompts that are still "new"
  /// 2. prompts that were skipped or completed (when nothing new is left)
  /// 3. saved prompts (only when nothing else exists)
  Future<Prompt?> _pickAndStore(
    Transaction txn,
    String today,
    int salt,
    String? excludeId,
  ) async {
    Future<List<String>> ids(String where) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'drawing_prompts',
        columns: <String>['id'],
        where: where,
        orderBy: 'id ASC',
      );
      return rows.map((Map<String, Object?> r) => r['id'] as String).toList();
    }

    List<String> candidates = await ids("status = 'new'");
    if (candidates.isEmpty) {
      candidates = await ids("status IN ('skipped', 'completed')");
    }
    if (candidates.isEmpty) {
      candidates = await ids("status = 'saved'");
    }
    if (excludeId != null && candidates.length > 1) {
      candidates = candidates.where((String id) => id != excludeId).toList();
    }
    if (candidates.isEmpty) return null;

    final String chosen =
        candidates[pickPromptIndex(today, salt, candidates.length)];
    await txn.update(
      'drawing_prompts',
      <String, Object?>{'shown_date': today},
      where: 'id = ?',
      whereArgs: <Object?>[chosen],
    );
    await SettingsStore.set(txn, SettingKeys.dailyPromptDate, today);
    await SettingsStore.set(txn, SettingKeys.dailyPromptId, chosen);
    await SettingsStore.set(txn, SettingKeys.dailyPromptSalt, '$salt');
    return _byId(txn, chosen);
  }
}
