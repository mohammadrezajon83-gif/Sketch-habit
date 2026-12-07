/// Moods the user can pick (private, for personal reflection only).
const List<String> moodIds = <String>[
  'calm',
  'focused',
  'inspired',
  'tired',
  'frustrated',
  'low_energy',
];

/// Stored when only an energy level was chosen.
const String moodUnspecified = 'unspecified';

class MoodCount {
  const MoodCount(this.mood, this.count);

  final String mood;
  final int count;
}

class MoodAverage {
  const MoodAverage(this.mood, this.averageMinutes);

  final String mood;
  final double averageMinutes;
}

class EnergyStat {
  const EnergyStat(this.level, this.entries, this.averageDrawings);

  final int level;
  final int entries;

  /// Average number of drawings made on days with this energy level.
  final double averageDrawings;
}

class MoodInsights {
  const MoodInsights({
    this.totalEntries = 0,
    this.moodCounts = const <MoodCount>[],
    this.averageSessionByMood = const <MoodAverage>[],
    this.energy = const <EnergyStat>[],
  });

  final int totalEntries;

  /// Most common first.
  final List<MoodCount> moodCounts;
  final List<MoodAverage> averageSessionByMood;

  /// Always 5 items, level 1 to 5.
  final List<EnergyStat> energy;

  MoodCount? get mostCommon => moodCounts.isEmpty ? null : moodCounts.first;
}
