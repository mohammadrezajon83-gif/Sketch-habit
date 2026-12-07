import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/strings/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../domain/mood/mood.dart';
import '../../../state/mood_controller.dart';
import '../../mood/mood_picker.dart';
import 'bar_chart_card.dart';

/// Private patterns from the user's own mood notes.
/// For personal reflection only. No medical or psychological claims.
class MoodInsightsCard extends StatelessWidget {
  const MoodInsightsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final MoodInsights insights = context.watch<MoodController>().insights;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final MoodCount? top = insights.mostCommon;
    final bool hasEnergy = insights.energy.any((EnergyStat e) => e.entries > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.self_improvement, color: scheme.primary),
                  const SizedBox(width: AppSpacing.s),
                  Expanded(
                    child: Text(AppStrings.moodTitle, style: textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s),
              if (insights.totalEntries == 0)
                Text(AppStrings.moodNoData, style: textTheme.bodyMedium)
              else if (top != null)
                Text(
                  AppStrings.moodMostCommon(
                    AppStrings.moodLabel(top.mood),
                    top.count,
                  ),
                  style: textTheme.bodyMedium,
                ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                AppStrings.moodNote,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              FilledButton.tonalIcon(
                onPressed: () => showMoodSheet(context),
                icon: const Icon(Icons.edit_note),
                label: const Text(AppStrings.moodLogButton),
              ),
            ],
          ),
        ),
        if (insights.moodCounts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          CategoryBarsCard(
            title: AppStrings.moodTitle,
            items: <CategoryItem>[
              for (final MoodCount c in insights.moodCounts)
                CategoryItem(label: AppStrings.moodLabel(c.mood), count: c.count),
            ],
          ),
        ],
        if (insights.averageSessionByMood.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.moodAvgSession, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s),
                for (final MoodAverage a in insights.averageSessionByMood)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppStrings.moodLabel(a.mood),
                            style: textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          AppStrings.moodMinutes(a.averageMinutes),
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (hasEnergy) ...[
          const SizedBox(height: AppSpacing.m),
          BarChartCard(
            title: AppStrings.moodEnergyChart,
            items: <BarItem>[
              for (final EnergyStat e in insights.energy)
                BarItem(
                  label: '${e.level}',
                  value: e.averageDrawings,
                  valueText: e.averageDrawings.toStringAsFixed(1),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
