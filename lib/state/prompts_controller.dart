import 'package:flutter/foundation.dart';

import '../data/repositories/prompt_repository.dart';
import '../domain/prompts/prompt.dart';

class PromptsController extends ChangeNotifier {
  PromptsController({required this.repository, this.enabled = true});

  final PromptRepository repository;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  Prompt? _today;
  int _revision = 0;
  bool _disposed = false;

  Prompt? get today => _today;

  /// Goes up after every change. Screens use it to load their data again.
  int get revision => _revision;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    if (!enabled) return;
    try {
      await repository.seedBuiltins();
      _today = await repository.getToday();
    } catch (_) {
      _today = null;
    }
    _revision += 1;
    _notify();
  }

  /// Call again when the day may have changed.
  Future<void> refreshToday() async {
    if (!enabled) return;
    try {
      _today = await repository.getToday();
    } catch (_) {}
    _revision += 1;
    _notify();
  }

  Future<void> skipToday() async {
    _today = await repository.skipToday();
    _revision += 1;
    _notify();
  }

  Future<void> setSaved(String id, bool saved) async {
    await repository.setSaved(id, saved);
    await refreshToday();
  }

  Future<void> setCompleted(String id, bool completed) async {
    await repository.setCompleted(id, completed);
    await refreshToday();
  }

  Future<void> createCustom({
    required String text,
    required String category,
    required String notes,
  }) async {
    await repository.createCustom(text: text, category: category, notes: notes);
    await refreshToday();
  }

  Future<void> updateCustom(
    String id, {
    required String text,
    required String category,
    required String notes,
  }) async {
    await repository.updateCustom(
      id,
      text: text,
      category: category,
      notes: notes,
    );
    await refreshToday();
  }

  Future<void> deleteCustom(String id) async {
    await repository.deleteCustom(id);
    await refreshToday();
  }

  Future<void> attachDrawings(String promptId, List<String> ids) async {
    await repository.attachDrawings(promptId, ids);
    _revision += 1;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
