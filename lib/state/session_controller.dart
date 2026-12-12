import 'package:flutter/foundation.dart';

import '../data/repositories/session_repository.dart';
import '../domain/sessions/drawing_session.dart';
import '../services/reminder_service.dart';

/// The drawing timer. The running session lives in the database, so it
/// survives backgrounding, a locked screen and restarts of the app.
class SessionController extends ChangeNotifier {
  SessionController({
    required this.repository,
    required this.onDataChanged,
    this.reminders,
    this.enabled = true,
  });

  final SessionRepository repository;

  /// Called when saved time changes, so the Progress numbers update.
  final Future<void> Function() onDataChanged;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  /// Used to tell the user when a timer goal is reached (optional).
  final ReminderService? reminders;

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

  /// When the goal will be reached, tell the user even if the app is closed.
  Future<void> _planGoalAlert() async {
    final DrawingSession? s = _active;
    final int? goal = s?.goalSeconds;
    if (reminders == null || s == null || goal == null) return;
    if (s.status != SessionStatus.running) return;
    final int left = goal - s.elapsedSecondsAt(DateTime.now());
    if (left <= 0) return;
    try {
      await reminders!.scheduleTimerGoal(DateTime.now().add(Duration(seconds: left)));
    } catch (_) {}
  }

  Future<void> _cancelGoalAlert() async {
    try {
      await reminders?.cancelTimerGoal();
    } catch (_) {}
  }

  Future<void> start({int? goalSeconds}) async {
    _active = await repository.start(goalSeconds: goalSeconds);
    _notify();
    await _planGoalAlert();
  }

  Future<void> pause() async {
    _active = await repository.pause();
    _notify();
    await _cancelGoalAlert();
  }

  Future<void> resume() async {
    _active = await repository.resume();
    _notify();
    await _planGoalAlert();
  }

  /// Ends the session and returns it, so a summary can be shown.
  Future<DrawingSession> stop() async {
    final DrawingSession finished = await repository.stop();
    _active = null;
    _notify();
    await _cancelGoalAlert();
    await onDataChanged();
    return finished;
  }

  Future<void> reset() async {
    await repository.reset();
    _active = null;
    _notify();
    await _cancelGoalAlert();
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
