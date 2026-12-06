import 'package:flutter/foundation.dart';

import '../data/repositories/session_repository.dart';
import '../domain/sessions/drawing_session.dart';

/// The drawing timer. The running session lives in the database, so it
/// survives backgrounding, a locked screen and restarts of the app.
class SessionController extends ChangeNotifier {
  SessionController({
    required this.repository,
    required this.onDataChanged,
    this.enabled = true,
  });

  final SessionRepository repository;

  /// Called when saved time changes, so the Progress numbers update.
  final Future<void> Function() onDataChanged;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  DrawingSession? _active;
  bool _disposed = false;

  DrawingSession? get active => _active;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    if (!enabled) return;
    try {
      _active = await repository.getActive();
    } catch (_) {
      _active = null;
    }
    _notify();
  }

  Future<void> start({int? goalSeconds}) async {
    _active = await repository.start(goalSeconds: goalSeconds);
    _notify();
  }

  Future<void> pause() async {
    _active = await repository.pause();
    _notify();
  }

  Future<void> resume() async {
    _active = await repository.resume();
    _notify();
  }

  /// Ends the session and returns it, so a summary can be shown.
  Future<DrawingSession> stop() async {
    final DrawingSession finished = await repository.stop();
    _active = null;
    _notify();
    await onDataChanged();
    return finished;
  }

  Future<void> reset() async {
    await repository.reset();
    _active = null;
    _notify();
  }

  Future<void> saveSummary(
    String id, {
    required int durationSeconds,
    required String notes,
  }) async {
    await repository.saveSummary(
      id,
      durationSeconds: durationSeconds,
      notes: notes,
    );
    await onDataChanged();
  }

  Future<void> attachDrawings(String sessionId, List<String> ids) async {
    await repository.attachDrawings(sessionId, ids);
    await onDataChanged();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
