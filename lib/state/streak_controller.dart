import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/repositories/freeze_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/streak_repository.dart';

class StreakController extends ChangeNotifier {
  StreakController({
    required this.repository,
    required this.freezeRepository,
    required this.settingsRepository,
    this.enabled = true,
  });

  final StreakRepository repository;
  final FreezeRepository freezeRepository;
  final SettingsRepository settingsRepository;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  StreakSummary? _summary;
  FreezeStatus? _freezeStatus;
  String? _error;
  bool _disposed = false;
  Timer? _midnightTimer;

  StreakSummary? get summary => _summary;
  FreezeStatus? get freezeStatus => _freezeStatus;
  String? get error => _error;

  /// Recalculates everything from the stored data.
  Future<void> refresh() async {
    if (!enabled) return;
    try {
      final StreakSummary summary = await repository.load();
      await freezeRepository.awardEarnedFreezes(
        summary.result,
        longestRecord: summary.longestRecord,
      );
      final FreezeStatus status = await freezeRepository.status();
      _summary = summary;
      _freezeStatus = status;
      _error = null;
    } catch (e) {
      _error = e.toString();
    }
    if (_disposed) return;
    _scheduleMidnightRefresh();
    notifyListeners();
  }

  /// Uses one freeze for [date], then recalculates. Throws FreezeException.
  Future<void> useFreeze(String date) async {
    await freezeRepository.useFreeze(date, today: _summary?.today);
    await refresh();
  }

  /// Chooses this week's rest day, then recalculates. Throws RestDayException.
  Future<void> chooseRestDay(String date) async {
    await settingsRepository.chooseRestDate(date, today: _summary?.today);
    await refresh();
  }

  /// When the date changes while the app stays open, calculate again.
  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final DateTime now = DateTime.now();
    final DateTime next = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
    _midnightTimer = Timer(next.difference(now), refresh);
  }

  @override
  void dispose() {
    _disposed = true;
    _midnightTimer?.cancel();
    super.dispose();
  }
}
