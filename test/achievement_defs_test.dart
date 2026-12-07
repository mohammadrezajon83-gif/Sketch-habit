import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/domain/achievements/achievement_defs.dart';

List<int> targets(AchievementGroup g) => allAchievements
    .where((AchievementDef d) => d.group == g)
    .map((AchievementDef d) => d.target)
    .toList();

void main() {
  test('the achievements are exactly the planned ones', () {
    expect(targets(AchievementGroup.streak),
        <int>[1, 7, 30, 50, 100, 180, 365, 500, 1000]);
    expect(targets(AchievementGroup.drawings), <int>[10, 50, 100, 500, 1000]);
    expect(targets(AchievementGroup.time), <int>[10, 50, 100, 500]);
    expect(targets(AchievementGroup.consistency).length, 4);
    expect(targets(AchievementGroup.challenges), <int>[1, 5, 20]);
    expect(allAchievements.length, 25);
  });

  test('ids are unique', () {
    final Set<String> ids = allAchievements.map((d) => d.id).toSet();
    expect(ids.length, allAchievements.length);
  });

  AchievementDef byId(String id) =>
      allAchievements.firstWhere((AchievementDef d) => d.id == id);

  test('reached and progress', () {
    const AchievementMetrics m = AchievementMetrics(longestStreak: 30, totalHours: 2.5);
    expect(isAchievementReached(byId('streak_30'), m), isTrue);
    expect(isAchievementReached(byId('streak_50'), m), isFalse);
    expect(achievementProgress(byId('streak_50'), m), closeTo(0.6, 0.0001));
    expect(achievementProgress(byId('hours_10'), m), closeTo(0.25, 0.0001));
    expect(achievementProgress(byId('streak_7'), m), 1.0);
  });

  test('each rule uses its own number', () {
    const AchievementMetrics m = AchievementMetrics(
      totalDrawings: 10,
      bestWeekDays: 5,
      bestMonthDays: 19,
      totalActiveDays: 100,
      completedChallenges: 1,
    );
    expect(isAchievementReached(byId('drawings_10'), m), isTrue);
    expect(isAchievementReached(byId('drawings_50'), m), isFalse);
    expect(isAchievementReached(byId('consistency_week_5'), m), isTrue);
    expect(isAchievementReached(byId('consistency_month_20'), m), isFalse);
    expect(isAchievementReached(byId('consistency_days_100'), m), isTrue);
    expect(isAchievementReached(byId('consistency_days_365'), m), isFalse);
    expect(isAchievementReached(byId('challenges_1'), m), isTrue);
    expect(isAchievementReached(byId('challenges_5'), m), isFalse);
  });
}
