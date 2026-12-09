import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/stats_repository.dart';
import '../../data/repositories/streak_repository.dart';
import '../../state/stats_controller.dart';
import '../../state/streak_controller.dart';
import 'widgets/activity_heatmap.dart';
import '../memories/memories_cards.dart';
import '../skills/skills_screen.dart';
import 'widgets/bar_chart_card.dart';
import 'widgets/mood_insights_card.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  String _monthLabel(MonthValue v) => AppStrings.monthsShort[v.month - 1];

  List<BarItem> _monthBars(
    List<MonthValue> values,
    String Function(double) format,
  ) {
    return <BarItem>[
      for (final MonthValue v in values)
        BarItem(label: _monthLabel(v), value: v.value, valueText: format(v.value)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final StatsController stats = context.watch<StatsController>();
    final StreakSummary? streak = context.watch<StreakController>().summary;
    final StatsSnapshot? data = stats.snapshot;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    Widget body;
    if (data == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Text(
            stats.error == null
                ? AppStrings.progressLoading
                : '${AppStrings.progressError}\n${stats.error}',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
        ),
      );
    } else {
      final List<_Stat> tiles = <_Stat>[
        _Stat(
          AppStrings.statCurrentStreak,
          '${streak?.result.currentStreak ?? 0}',
        ),
        _Stat(AppStrings.statLongest, '${streak?.longestRecord ?? 0}'),
        _Stat(AppStrings.statTotalDays, '${data.totalActiveDays}'),
        _Stat(AppStrings.statTotalDrawings, '${data.totalDrawings}'),
        _Stat(AppStrings.statSessions, '${data.totalSessions}'),
        _Stat(AppStrings.statTime, AppStrings.durationLabel(data.totalMinutes)),
        _Stat(
          AppStrings.statAvgSession,
          data.averageSessionMinutes > 0
              ? AppStrings.durationLabel(data.averageSessionMinutes)
              : '-',
        ),
        _Stat(AppStrings.statWeek, '${data.activeDaysThisWeek}'),
        _Stat(AppStrings.statMonth, '${data.activeDaysThisMonth}'),
      ];

      final List<Widget> sections = <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            const double spacing = AppSpacing.m;
            final double width = (constraints.maxWidth - spacing) / 2;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final _Stat tile in tiles)
                  SizedBox(width: width, child: _StatTile(stat: tile)),
              ],
            );
          },
        ),
      ];

      sections.add(const MemoriesSection());
      sections.add(const _SkillsCard());

      if (data.totalDrawings == 0) {
        sections.add(
          AppCard(
            child: Text(AppStrings.progressEmpty, style: textTheme.bodyMedium),
          ),
        );
      } else {
        sections.addAll(<Widget>[
          ActivityHeatmap(
            drawingsPerDay: data.drawingsPerDay,
            today: data.today,
          ),
          BarChartCard(
            title: AppStrings.chartDrawingsByMonth,
            subtitle: AppStrings.chartLast12Months,
            items: _monthBars(
              data.drawingsByMonth,
              (double v) => v.round().toString(),
            ),
          ),
          BarChartCard(
            title: AppStrings.chartHoursByMonth,
            subtitle: AppStrings.chartLast12Months,
            items: _monthBars(
              data.hoursByMonth,
              (double v) => v.toStringAsFixed(1),
            ),
          ),
          BarChartCard(
            title: AppStrings.chartFrequency,
            subtitle: AppStrings.chartLast12Months,
            items: _monthBars(
              data.activeDaysByMonth,
              (double v) => v.round().toString(),
            ),
          ),
          BarChartCard(
            title: AppStrings.chartWeekly,
            subtitle: AppStrings.chartLast12Weeks,
            labelEvery: 2,
            items: <BarItem>[
              for (final WeekValue w in data.activeDaysByWeek)
                BarItem(
                  label: _weekLabel(w.weekStart),
                  value: w.value.toDouble(),
                  valueText: '${w.value}',
                ),
            ],
          ),
          CategoryBarsCard(
            title: AppStrings.chartCategories,
            items: <CategoryItem>[
              for (final CategoryCount c in data.categories)
                CategoryItem(
                  label: c.category == null
                      ? AppStrings.chartUncategorized
                      : AppStrings.categoryLabel(c.category!),
                  count: c.count,
                ),
            ],
          ),
          BarChartCard(
            title: AppStrings.chartYearly,
            items: <BarItem>[
              for (final YearValue y in data.activeDaysByYear.reversed)
                BarItem(
                  label: '${y.year}',
                  value: y.value.toDouble(),
                  valueText: '${y.value}',
                ),
            ],
          ),
        ]);
      }

      sections.add(const MoodInsightsCard());

      sections.add(
        Text(
          AppStrings.progressNote,
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      );

      body = ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.m),
        itemCount: sections.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(height: AppSpacing.m),
        itemBuilder: (BuildContext context, int index) => sections[index],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navProgress)),
      body: body,
    );
  }

  /// "2026-11-30" -> "30/11"
  String _weekLabel(String weekStart) {
    final List<String> parts = weekStart.split('-');
    return '${int.parse(parts[2])}/${int.parse(parts[1])}';
  }
}

class _Stat {
  const _Stat(this.label, this.value);

  final String label;
  final String value;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.stat});

  final _Stat stat;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Semantics(
        label: '${stat.label}: ${stat.value}',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              stat.value,
              style: textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              stat.label,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkillsCard extends StatelessWidget {
  const _SkillsCard();

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => const SkillsScreen(),
          ),
        );
      },
      child: Row(
        children: [
          Icon(Icons.school_outlined, color: scheme.primary),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.skillsTitle, style: textTheme.titleMedium),
                Text(
                  AppStrings.skillsSubtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
