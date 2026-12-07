import 'package:flutter/material.dart';

import '../../../domain/achievements/achievement_defs.dart';

const List<Color> _tierColors = <Color>[
  Color(0xFFB07A4B), // bronze
  Color(0xFF8D99A6), // silver
  Color(0xFFE0A526), // gold
  Color(0xFF2FA37A), // emerald
  Color(0xFF3D7DD8), // sapphire
  Color(0xFFD14B5A), // ruby
  Color(0xFF8E5BD1), // amethyst
  Color(0xFF3FB6C9), // aqua
  Color(0xFFE2622B), // ember
];

/// Which step of its group an achievement is (0 = the first one).
int _tierIndex(AchievementDef def) {
  int index = 0;
  for (final AchievementDef other in allAchievements) {
    if (other.group != def.group) continue;
    if (other.id == def.id) return index;
    index += 1;
  }
  return 0;
}

IconData achievementIcon(AchievementDef def) {
  switch (def.group) {
    case AchievementGroup.streak:
      return Icons.local_fire_department;
    case AchievementGroup.drawings:
      return Icons.brush;
    case AchievementGroup.time:
      return Icons.hourglass_bottom;
    case AchievementGroup.challenges:
      return def.target == 1 ? Icons.flag : Icons.emoji_events;
    case AchievementGroup.consistency:
      switch (def.id) {
        case 'consistency_week_5':
          return Icons.date_range;
        case 'consistency_month_20':
          return Icons.calendar_month;
        case 'consistency_days_100':
          return Icons.event_available;
        default:
          return Icons.workspace_premium;
      }
  }
}

/// The small label on the badge, for example "30d" or "100".
String achievementBadgeLabel(AchievementDef def) {
  switch (def.group) {
    case AchievementGroup.streak:
      return '${def.target}d';
    case AchievementGroup.time:
      return '${def.target}h';
    case AchievementGroup.consistency:
      if (def.id == 'consistency_week_5') return '5/wk';
      if (def.id == 'consistency_month_20') return '20/mo';
      return '${def.target}';
    case AchievementGroup.drawings:
    case AchievementGroup.challenges:
      return '${def.target}';
  }
}

/// A round badge. Every achievement looks different: its own icon, its own
/// colour and its own number. Locked badges are grey with a progress ring.
class AchievementBadge extends StatelessWidget {
  const AchievementBadge({
    super.key,
    required this.def,
    required this.unlocked,
    this.progress = 0,
    this.size = 72,
  });

  final AchievementDef def;
  final bool unlocked;
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color color = _tierColors[_tierIndex(def) % _tierColors.length];
    final Color grey = scheme.onSurfaceVariant.withAlpha(140);
    final Color light = Color.lerp(color, Colors.white, 0.35) ?? color;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!unlocked)
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 4,
                color: color,
                backgroundColor: scheme.onSurface.withAlpha(25),
              ),
            ),
          Container(
            width: size - 10,
            height: size - 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: unlocked
                  ? RadialGradient(colors: <Color>[light, color])
                  : null,
              color: unlocked ? null : scheme.onSurface.withAlpha(18),
              boxShadow: unlocked
                  ? <BoxShadow>[
                      BoxShadow(
                        color: color.withAlpha(90),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              achievementIcon(def),
              size: size * 0.42,
              color: unlocked ? Colors.white : grey,
            ),
          ),
          Positioned(
            bottom: 0,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: size * 0.1,
                vertical: size * 0.02,
              ),
              decoration: BoxDecoration(
                color: unlocked ? color : scheme.surface,
                borderRadius: BorderRadius.circular(size * 0.16),
                border: unlocked ? null : Border.all(color: grey),
              ),
              child: Text(
                achievementBadgeLabel(def),
                style: TextStyle(
                  fontSize: size * 0.16,
                  fontWeight: FontWeight.w700,
                  color: unlocked ? Colors.white : grey,
                ),
              ),
            ),
          ),
          if (!unlocked)
            Positioned(
              top: 2,
              right: 2,
              child: Icon(Icons.lock, size: size * 0.2, color: grey),
            ),
        ],
      ),
    );
  }
}
