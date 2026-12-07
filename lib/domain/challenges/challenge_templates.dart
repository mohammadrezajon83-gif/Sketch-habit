import '../../core/utils/date_utils.dart';

/// A kind of weekly challenge. Progress is always counted from real data.
class ChallengeTemplate {
  const ChallengeTemplate(this.key, this.type, this.arg, this.target);

  /// Never change a key: completed challenges are stored under it.
  final String key;

  /// sessions | category_drawings | skill_days | minutes | drawings | active_days
  final String type;

  /// The category or skill the challenge is about, if any.
  final String? arg;
  final int target;
}

const List<ChallengeTemplate> challengeTemplates = <ChallengeTemplate>[
  ChallengeTemplate('sessions_5', 'sessions', null, 5),
  ChallengeTemplate('portraits_7', 'category_drawings', 'portrait', 7),
  ChallengeTemplate('gestures_10', 'category_drawings', 'gesture_drawing', 10),
  ChallengeTemplate('anatomy_days_4', 'skill_days', 'anatomy', 4),
  ChallengeTemplate('minutes_120', 'minutes', null, 120),
  ChallengeTemplate('drawings_5', 'drawings', null, 5),
  ChallengeTemplate('days_5', 'active_days', null, 5),
];

ChallengeTemplate? challengeTemplateByKey(String key) {
  for (final ChallengeTemplate t in challengeTemplates) {
    if (t.key == key) return t;
  }
  return null;
}

/// How many challenges are offered each week.
const int challengesPerWeek = 3;

/// The challenges of the week that starts on [weekStart] (a Monday).
/// The same week always gives the same three, and they rotate week by week.
List<ChallengeTemplate> challengesForWeek(String weekStart) {
  // 2024-01-01 was a Monday.
  final int weekNumber = daysBetweenKeys('2024-01-01', weekStart) ~/ 7;
  final int count = challengeTemplates.length;
  final int first = ((weekNumber * challengesPerWeek) % count + count) % count;
  return <ChallengeTemplate>[
    for (int i = 0; i < challengesPerWeek; i++)
      challengeTemplates[(first + i) % count],
  ];
}

class WeeklyChallenge {
  const WeeklyChallenge({
    required this.id,
    required this.template,
    required this.weekStart,
    required this.target,
    required this.progress,
    this.completedAt,
  });

  final String id;
  final ChallengeTemplate template;
  final String weekStart;
  final int target;

  /// Counted from real data this week.
  final int progress;
  final String? completedAt;

  bool get isCompleted => completedAt != null;

  double get ratio {
    if (target <= 0) return 1;
    final double r = progress / target;
    return r > 1 ? 1 : r;
  }
}
