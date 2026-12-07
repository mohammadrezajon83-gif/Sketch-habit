import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/achievement_repository.dart';
import '../../domain/achievements/achievement_defs.dart';
import '../../domain/challenges/challenge_templates.dart';
import '../../state/rewards_controller.dart';
import 'widgets/achievement_badge.dart';

/// The collection of badges and this week's optional challenges.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  String _valueText(AchievementDef def, double value) {
    if (def.group == AchievementGroup.time) return value.toStringAsFixed(1);
    return '${value.floor()}';
  }

  void _showDetails(BuildContext context, AchievementStatus status) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.l,
              0,
              AppSpacing.l,
              AppSpacing.l,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AchievementBadge(
                  def: status.def,
                  unlocked: status.unlocked,
                  progress: status.progress,
                  size: 96,
                ),
                const SizedBox(height: AppSpacing.m),
                Text(
                  AppStrings.achievementTitle(status.def.id),
                  style: textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppStrings.achievementDescription(status.def.id),
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.m),
                Text(
                  status.unlocked
                      ? AppStrings.achUnlockedOn(
                          formatDateKey(status.unlockedAt!.substring(0, 10)),
                        )
                      : AppStrings.achProgress(
                          _valueText(status.def, status.value),
                          '${status.def.target}',
                        ),
                  style: textTheme.titleSmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final RewardsController rewards = context.watch<RewardsController>();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final List<AchievementStatus> statuses = rewards.statuses;

    Widget body;
    if (statuses.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Text(
            rewards.error == null
                ? AppStrings.homeLoading
                : '${AppStrings.homeError}\n${rewards.error}',
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      final int unlocked = rewards.unlockedCount;
      final List<Widget> children = <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.achUnlockedOf(unlocked, statuses.length),
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.s),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: statuses.isEmpty ? 0 : unlocked / statuses.length,
                  minHeight: 10,
                  backgroundColor: scheme.onSurface.withAlpha(20),
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              Text(
                AppStrings.achChallengesDone(rewards.completedChallenges),
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        // ----- weekly challenges -----
        Text(AppStrings.achWeekTitle, style: textTheme.titleMedium),
        Text(
          AppStrings.achWeekOptional,
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        for (final WeeklyChallenge c in rewards.week) _ChallengeCard(challenge: c),
      ];

      // ----- badge groups -----
      for (final AchievementGroup group in AchievementGroup.values) {
        final List<AchievementStatus> items =
            statuses.where((AchievementStatus s) => s.def.group == group).toList();
        if (items.isEmpty) continue;
        children.add(
          Text(
            AppStrings.achievementGroupTitle(group.name),
            style: textTheme.titleMedium,
          ),
        );
        children.add(
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              const double spacing = AppSpacing.s;
              final double width = (constraints.maxWidth - spacing * 2) / 3;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final AchievementStatus status in items)
                    SizedBox(
                      width: width,
                      child: _BadgeTile(
                        status: status,
                        valueText: _valueText(status.def, status.value),
                        onTap: () => _showDetails(context, status),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      }

      body = ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.m),
        itemCount: children.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(height: AppSpacing.s),
        itemBuilder: (BuildContext context, int index) => children[index],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navAchievements)),
      body: body,
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({
    required this.status,
    required this.valueText,
    required this.onTap,
  });

  final AchievementStatus status;
  final String valueText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final String statusText = status.unlocked
        ? formatDateKey(status.unlockedAt!.substring(0, 10))
        : AppStrings.achProgress(valueText, '${status.def.target}');

    return Semantics(
      button: true,
      label: '${AppStrings.achievementTitle(status.def.id)}. '
          '${status.unlocked ? AppStrings.achUnlockedOn(statusText) : statusText}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.s,
          ),
          child: Column(
            children: [
              AchievementBadge(
                def: status.def,
                unlocked: status.unlocked,
                progress: status.progress,
                size: 64,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                AppStrings.achievementTitle(status.def.id),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium,
              ),
              const SizedBox(height: 2),
              Text(
                statusText,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({required this.challenge});

  final WeeklyChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String title =
        AppStrings.challengeTitle(challenge.template.key, challenge.target);
    final String progress =
        AppStrings.challengeProgress(challenge.progress, challenge.target);

    return Semantics(
      label: '$title. ${challenge.isCompleted ? AppStrings.challengeDone : progress}',
      excludeSemantics: true,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  challenge.isCompleted
                      ? Icons.check_circle
                      : Icons.flag_outlined,
                  color: challenge.isCompleted
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.s),
                Expanded(child: Text(title, style: textTheme.titleSmall)),
                Text(
                  challenge.isCompleted ? AppStrings.challengeDone : progress,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: challenge.isCompleted ? 1 : challenge.ratio,
                minHeight: 8,
                backgroundColor: scheme.onSurface.withAlpha(20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
