/// Practice Activity and Self-Assessed Confidence for one skill.
/// Practice Activity only counts how much you practise. It never claims that
/// you are getting better.
class SkillStat {
  const SkillStat({
    required this.skillId,
    this.drawings = 0,
    this.activeDays = 0,
    this.minutes = 0,
    this.lastDate,
    this.recentDrawings = 0,
    this.confidence,
  });

  final String skillId;
  final int drawings;
  final int activeDays;

  /// Practice time. A session's time is shared between its drawings.
  final double minutes;
  final String? lastDate;

  /// Drawings of the last 30 days.
  final int recentDrawings;

  /// The user's own rating, 1 to 5, or null.
  final int? confidence;
}
