enum AchievementGroup { streak, drawings, time, consistency, challenges }

enum AchievementMetric {
  longestStreak,
  totalDrawings,
  totalHours,
  bestWeekDays,
  bestMonthDays,
  totalActiveDays,
  completedChallenges,
}

class AchievementDef {
  const AchievementDef(this.id, this.group, this.metric, this.target);

  /// Never change an id: unlock dates are stored under it.
  final String id;
  final AchievementGroup group;
  final AchievementMetric metric;

  /// The number to reach (days, drawings, hours, ...).
  final int target;
}

/// All the numbers the achievements are measured against.
class AchievementMetrics {
  const AchievementMetrics({
    this.longestStreak = 0,
    this.totalDrawings = 0,
    this.totalHours = 0,
    this.bestWeekDays = 0,
    this.bestMonthDays = 0,
    this.totalActiveDays = 0,
    this.completedChallenges = 0,
  });

  /// The longest-streak RECORD (it never goes down).
  final int longestStreak;
  final int totalDrawings;
  final double totalHours;

  /// Most drawing days in one Monday-Sunday week.
  final int bestWeekDays;

  /// Most drawing days in one calendar month.
  final int bestMonthDays;
  final int totalActiveDays;
  final int completedChallenges;

  double valueFor(AchievementMetric metric) {
    switch (metric) {
      case AchievementMetric.longestStreak:
        return longestStreak.toDouble();
      case AchievementMetric.totalDrawings:
        return totalDrawings.toDouble();
      case AchievementMetric.totalHours:
        return totalHours;
      case AchievementMetric.bestWeekDays:
        return bestWeekDays.toDouble();
      case AchievementMetric.bestMonthDays:
        return bestMonthDays.toDouble();
      case AchievementMetric.totalActiveDays:
        return totalActiveDays.toDouble();
      case AchievementMetric.completedChallenges:
        return completedChallenges.toDouble();
    }
  }
}

/// The current value of an achievement's metric.
double achievementValue(AchievementDef def, AchievementMetrics metrics) {
  return metrics.valueFor(def.metric);
}

/// 0.0 to 1.0
double achievementProgress(AchievementDef def, AchievementMetrics metrics) {
  final double value = achievementValue(def, metrics);
  if (def.target <= 0) return 1;
  final double ratio = value / def.target;
  if (ratio < 0) return 0;
  return ratio > 1 ? 1 : ratio;
}

bool isAchievementReached(AchievementDef def, AchievementMetrics metrics) {
  return achievementValue(def, metrics) >= def.target;
}

/// Every achievement. Only ever ADD to this list.
const List<AchievementDef> allAchievements = <AchievementDef>[
  // Streak
  AchievementDef('streak_1', AchievementGroup.streak, AchievementMetric.longestStreak, 1),
  AchievementDef('streak_7', AchievementGroup.streak, AchievementMetric.longestStreak, 7),
  AchievementDef('streak_30', AchievementGroup.streak, AchievementMetric.longestStreak, 30),
  AchievementDef('streak_50', AchievementGroup.streak, AchievementMetric.longestStreak, 50),
  AchievementDef('streak_100', AchievementGroup.streak, AchievementMetric.longestStreak, 100),
  AchievementDef('streak_180', AchievementGroup.streak, AchievementMetric.longestStreak, 180),
  AchievementDef('streak_365', AchievementGroup.streak, AchievementMetric.longestStreak, 365),
  AchievementDef('streak_500', AchievementGroup.streak, AchievementMetric.longestStreak, 500),
  AchievementDef('streak_1000', AchievementGroup.streak, AchievementMetric.longestStreak, 1000),
  // Drawings
  AchievementDef('drawings_10', AchievementGroup.drawings, AchievementMetric.totalDrawings, 10),
  AchievementDef('drawings_50', AchievementGroup.drawings, AchievementMetric.totalDrawings, 50),
  AchievementDef('drawings_100', AchievementGroup.drawings, AchievementMetric.totalDrawings, 100),
  AchievementDef('drawings_500', AchievementGroup.drawings, AchievementMetric.totalDrawings, 500),
  AchievementDef('drawings_1000', AchievementGroup.drawings, AchievementMetric.totalDrawings, 1000),
  // Practice time
  AchievementDef('hours_10', AchievementGroup.time, AchievementMetric.totalHours, 10),
  AchievementDef('hours_50', AchievementGroup.time, AchievementMetric.totalHours, 50),
  AchievementDef('hours_100', AchievementGroup.time, AchievementMetric.totalHours, 100),
  AchievementDef('hours_500', AchievementGroup.time, AchievementMetric.totalHours, 500),
  // Consistency
  AchievementDef('consistency_week_5', AchievementGroup.consistency, AchievementMetric.bestWeekDays, 5),
  AchievementDef('consistency_month_20', AchievementGroup.consistency, AchievementMetric.bestMonthDays, 20),
  AchievementDef('consistency_days_100', AchievementGroup.consistency, AchievementMetric.totalActiveDays, 100),
  AchievementDef('consistency_days_365', AchievementGroup.consistency, AchievementMetric.totalActiveDays, 365),
  // Weekly challenges
  AchievementDef('challenges_1', AchievementGroup.challenges, AchievementMetric.completedChallenges, 1),
  AchievementDef('challenges_5', AchievementGroup.challenges, AchievementMetric.completedChallenges, 5),
  AchievementDef('challenges_20', AchievementGroup.challenges, AchievementMetric.completedChallenges, 20),
];
