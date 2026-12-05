import 'package:flutter/foundation.dart';

import '../data/repositories/streak_repository.dart';

class StreakController extends ChangeNotifier {
  StreakController({required this.repository, this.enabled = true});

  final StreakRepository repository;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  StreakSummary? _summary;
  String? _error;
  bool _disposed = false;

  StreakSummary? get summary => _summary;
  String? get error => _error;

  /// Recalculates the streak from the stored data.
  Future<void> refresh() async {
    if (!enabled) return;
    try {
      _summary = await repository.load();
      _error = null;
    } catch (e) {
      _error = e.toString();
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
