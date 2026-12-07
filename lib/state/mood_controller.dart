import 'package:flutter/foundation.dart';

import '../data/repositories/mood_repository.dart';
import '../domain/mood/mood.dart';

class MoodController extends ChangeNotifier {
  MoodController({required this.repository, this.enabled = true});

  final MoodRepository repository;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  MoodInsights _insights = const MoodInsights();
  bool _disposed = false;

  MoodInsights get insights => _insights;

  Future<void> refresh() async {
    if (!enabled) return;
    try {
      _insights = await repository.insights();
    } catch (_) {}
    if (!_disposed) notifyListeners();
  }

  Future<void> add({String? mood, int? energy}) async {
    await repository.add(mood: mood, energy: energy);
    await refresh();
  }

  Future<void> saveForSession({
    required String sessionId,
    required String activityDate,
    String? mood,
    int? energy,
  }) async {
    await repository.saveForSession(
      sessionId: sessionId,
      activityDate: activityDate,
      mood: mood,
      energy: energy,
    );
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
