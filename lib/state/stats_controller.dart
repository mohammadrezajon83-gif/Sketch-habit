import 'package:flutter/foundation.dart';

import '../data/repositories/stats_repository.dart';

class StatsController extends ChangeNotifier {
  StatsController({required this.repository, this.enabled = true});

  final StatsRepository repository;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  StatsSnapshot? _snapshot;
  String? _error;
  bool _disposed = false;

  StatsSnapshot? get snapshot => _snapshot;
  String? get error => _error;

  Future<void> reload() async {
    if (!enabled) return;
    try {
      _snapshot = await repository.load();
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
