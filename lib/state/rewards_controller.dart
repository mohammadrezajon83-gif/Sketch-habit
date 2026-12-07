import 'package:flutter/foundation.dart';

import '../core/strings/app_strings.dart';
import '../core/utils/date_utils.dart';
import '../data/repositories/achievement_repository.dart';
import '../data/repositories/challenge_repository.dart';
import '../domain/achievements/achievement_defs.dart';
import '../domain/challenges/challenge_templates.dart';

/// Something to celebrate: a new achievement or a finished weekly challenge.
class Celebration {
  const Celebration({
    required this.title,
    required this.subtitle,
    this.achievement,
  });

  final String title;
  final String subtitle;

  /// Set for achievements (shows its badge). null for challenges.
  final AchievementDef? achievement;
}

/// Achievements and weekly challenges. Everything is counted from the stored
/// data, and rewards are only ever added, never taken away.
class RewardsController extends ChangeNotifier {
  RewardsController({
    required this.achievements,
    required this.challenges,
    this.enabled = true,
  });

  final AchievementRepository achievements;
  final ChallengeRepository challenges;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  List<AchievementStatus> _statuses = <AchievementStatus>[];
  List<WeeklyChallenge> _week = <WeeklyChallenge>[];
  int _completedChallenges = 0;
  final List<Celebration> _pending = <Celebration>[];
  String? _error;
  bool _disposed = false;

  List<AchievementStatus> get statuses => _statuses;
  List<WeeklyChallenge> get week => _week;
  int get completedChallenges => _completedChallenges;
  String? get error => _error;
  bool get hasPending => _pending.isNotEmpty;

  int get unlockedCount => _statuses.where((s) => s.unlocked).length;

  /// Gives out the celebrations waiting to be shown (and clears them).
  List<Celebration> takePending() {
    final List<Celebration> items = List<Celebration>.of(_pending);
    _pending.clear();
    return items;
  }

  /// Checks challenges first, then achievements (a finished challenge can
  /// unlock a challenge achievement), and reloads what the screens show.
  Future<void> evaluateAll() async {
    if (!enabled) return;
    try {
      final String today = todayKey();

      final List<WeeklyChallenge> done = await challenges.evaluate(today);
      for (final WeeklyChallenge c in done) {
        _pending.add(
          Celebration(
            title: AppStrings.challengeTitle(c.template.key, c.target),
            subtitle: AppStrings.challengeCompleted,
          ),
        );
      }

      final List<AchievementDef> unlocked = await achievements.evaluateAndUnlock();
      for (final AchievementDef def in unlocked) {
        _pending.add(
          Celebration(
            title: AppStrings.achievementTitle(def.id),
            subtitle: AppStrings.achievementDescription(def.id),
            achievement: def,
          ),
        );
      }

      _statuses = await achievements.loadStatuses();
      _week = await challenges.loadWeek(today);
      _completedChallenges = await challenges.completedCount();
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
