import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/memories_repository.dart';
import '../../domain/memories/memory_models.dart';
import '../../domain/stats/stats_helpers.dart';
import '../../state/drawings_controller.dart';
import 'comparison_screen.dart';
import 'on_this_day_screen.dart';
import 'recaps_screen.dart';
import 'timeline_screen.dart';

void _open(BuildContext context, Widget screen) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (BuildContext context) => screen),
  );
}

/// The four memory tools, shown on the Progress screen.
class MemoriesSection extends StatelessWidget {
  const MemoriesSection({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String title, String subtitle, Widget screen) {
      final TextTheme textTheme = Theme.of(context).textTheme;
      final ColorScheme scheme = Theme.of(context).colorScheme;
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s),
        child: AppCard(
          onTap: () => _open(context, screen),
          child: Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleMedium),
                    Text(
                      subtitle,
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
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(AppStrings.memoriesTitle, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.s),
        tile(Icons.compare, AppStrings.memCompare, AppStrings.memCompareSub,
            const ComparisonScreen()),
        tile(Icons.history, AppStrings.memOnThisDay, AppStrings.memOnThisDaySub,
            const OnThisDayScreen()),
        tile(Icons.auto_stories_outlined, AppStrings.memRecaps,
            AppStrings.memRecapsSub, const RecapsScreen()),
        tile(Icons.timeline, AppStrings.memTimeline, AppStrings.memTimelineSub,
            const TimelineScreen()),
      ],
    );
  }
}

/// Home card: shown only when there are drawings from this day in the past.
class OnThisDayCard extends StatefulWidget {
  const OnThisDayCard({super.key});

  @override
  State<OnThisDayCard> createState() => _OnThisDayCardState();
}

class _OnThisDayCardState extends State<OnThisDayCard> {
  Future<List<OnThisDayItem>>? _future;
  int _revision = -1;
  String? _date;

  @override
  Widget build(BuildContext context) {
    final int revision = context.watch<DrawingsController>().revision;
    final String today = todayKey();
    if (_future == null || _revision != revision || _date != today) {
      _revision = revision;
      _date = today;
      _future = context.read<MemoriesRepository>().onThisDay(today);
    }
    return FutureBuilder<List<OnThisDayItem>>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<List<OnThisDayItem>> snap) {
        final List<OnThisDayItem> items = snap.data ?? const <OnThisDayItem>[];
        if (items.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.m),
          child: AppCard(
            onTap: () => _open(context, const OnThisDayScreen()),
            child: Row(
              children: [
                Icon(Icons.history, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Text(
                    AppStrings.onThisDayCard(items.length),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Home card, in the first days of a month: last month's recap is ready.
class RecapReadyCard extends StatefulWidget {
  const RecapReadyCard({super.key});

  @override
  State<RecapReadyCard> createState() => _RecapReadyCardState();
}

class _RecapReadyCardState extends State<RecapReadyCard> {
  Future<List<RecapSummary>>? _future;
  int _revision = -1;

  @override
  Widget build(BuildContext context) {
    final String today = todayKey();
    if (int.parse(today.substring(8, 10)) > 14) return const SizedBox.shrink();

    final int revision = context.watch<DrawingsController>().revision;
    if (_future == null || _revision != revision) {
      _revision = revision;
      _future = context.read<MemoriesRepository>().recapMonths();
    }
    final String previous =
        monthKeyOf(addDaysToKey(firstDayOfMonth(monthKeyOf(today)), -1));

    return FutureBuilder<List<RecapSummary>>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<List<RecapSummary>> snap) {
        final List<RecapSummary> months = snap.data ?? const <RecapSummary>[];
        RecapSummary? last;
        for (final RecapSummary m in months) {
          if (m.monthKey == previous) last = m;
        }
        if (last == null || last.finalized) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.m),
          child: AppCard(
            onTap: () => _open(context, RecapDetailScreen(monthKey: previous)),
            child: Row(
              children: [
                Icon(
                  Icons.auto_stories_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Text(
                    AppStrings.recapReady(monthLabelOf(previous)),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        );
      },
    );
  }
}
