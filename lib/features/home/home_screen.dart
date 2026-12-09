import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/freeze_repository.dart';
import '../../data/repositories/streak_repository.dart';
import '../../domain/models/drawing.dart';
import '../../domain/prompts/prompt.dart';
import '../../domain/streak/day_status.dart';
import '../../domain/stats/stats_helpers.dart';
import '../../domain/streak/freeze_rules.dart';
import '../../domain/streak/streak_engine.dart';
import '../../state/drawings_controller.dart';
import '../../state/navigation_controller.dart';
import '../../state/prompts_controller.dart';
import '../../state/session_controller.dart';
import '../../state/streak_controller.dart';
import '../sketchbook/add_edit_drawing_screen.dart';
import '../sketchbook/drawing_detail_screen.dart';
import '../memories/memories_cards.dart';
import '../prompts/prompts_screen.dart';
import '../settings/streak_settings_screen.dart';
import '../timer/timer_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';
import 'day_drawings_screen.dart';
import 'freeze_actions.dart';
import 'widgets/activity_calendar.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _openAdd(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => const AddEditDrawingScreen(),
      ),
    );
  }

  void _openTimer(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const TimerScreen(),
      ),
    );
  }

  void _openPrompts(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const PromptsScreen(),
      ),
    );
  }

  void _openDay(BuildContext context, String date) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => DayDrawingsScreen(date: date),
      ),
    );
  }

  /// The most recent missed day that a freeze could still protect.
  String? _recentMissedDay(StreakSummary summary, int windowDays) {
    for (int back = 1; back <= windowDays; back++) {
      final String day = addDaysToKey(summary.today, -back);
      if (statusOfDay(summary, day) == DayStatus.missed) return day;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final StreakController controller = context.watch<StreakController>();
    final StreakSummary? summary = controller.summary;
    final TextTheme textTheme = Theme.of(context).textTheme;

    Widget body;
    if (summary == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Text(
            controller.error == null
                ? AppStrings.homeLoading
                : '${AppStrings.homeError}\n${controller.error}',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
        ),
      );
    } else {
      final StreakResult result = summary.result;
      final ColorScheme scheme = Theme.of(context).colorScheme;
      final FreezeStatus? freeze = controller.freezeStatus;
      final String? missedDay = freeze == null
          ? null
          : _recentMissedDay(summary, FreezeRules.recoveryWindowDays);

      String message;
      if (result.activeToday) {
        message = AppStrings.homeMessageDone;
      } else if (result.currentStreak > 0) {
        message = AppStrings.homeMessageKeep;
      } else {
        message = AppStrings.homeMessageStart;
      }

      // Once there is a first drawing, ask for this week's rest day.
      final String thisWeek = weekStartKey(summary.today);
      final bool needsRestDay = summary.firstActiveDate != null &&
          !summary.restDates.any((String d) => weekStartKey(d) == thisWeek);
      final bool hasActiveSession =
          context.watch<SessionController>().active != null;
      final Prompt? todayPrompt = context.watch<PromptsController>().today;

      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.local_fire_department,
                      size: 56,
                      color: result.currentStreak > 0
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.streakDays(result.currentStreak),
                            style: textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            message,
                            style: textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (result.currentStreak > 0 &&
                    result.currentStreakCalendarDays != result.currentStreak)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s),
                    child: Text(
                      AppStrings.streakCalendarSpan(
                        result.currentStreakCalendarDays,
                      ),
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: AppStrings.statLongest,
                  value: '${summary.longestRecord}',
                ),
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: _StatTile(
                  label: AppStrings.statTotalDays,
                  value: '${result.totalActiveDays}',
                ),
              ),
            ],
          ),
          if (hasActiveSession) ...[
            const SizedBox(height: AppSpacing.m),
            _SessionCard(onOpen: () => _openTimer(context)),
          ],
          if (todayPrompt != null) ...[
            const SizedBox(height: AppSpacing.m),
            _PromptCard(
              prompt: todayPrompt,
              onOpen: () => _openPrompts(context),
            ),
          ],
          const OnThisDayCard(),
          const RecapReadyCard(),
          if (needsRestDay) ...[
            const SizedBox(height: AppSpacing.m),
            _RestPromptCard(
              onChoose: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) =>
                      const StreakSettingsScreen(),
                ),
              ),
            ),
          ],
          if (missedDay != null && freeze != null) ...[
            const SizedBox(height: AppSpacing.m),
            _FreezePromptCard(
              date: missedDay,
              available: freeze.available,
              onUse: () => confirmAndUseFreeze(context, missedDay),
            ),
          ],
          const SizedBox(height: AppSpacing.m),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.homeToday, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Icon(
                      result.activeToday
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: result.activeToday
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.s),
                    Expanded(
                      child: Text(
                        result.activeToday
                            ? AppStrings.homeTodayDone
                            : AppStrings.homeTodayPending,
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
                if (result.activeToday) ...[
                  const SizedBox(height: AppSpacing.m),
                  _TodayStrip(date: summary.today),
                ],
                const SizedBox(height: AppSpacing.m),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _openAdd(context),
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(
                      result.activeToday
                          ? AppStrings.homeAddAnother
                          : AppStrings.homeLogToday,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            child: ActivityCalendar(
              summary: summary,
              onDayTap: (String date) => _openDay(context, date),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.s,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => _openAdd(context),
                icon: const Icon(Icons.add),
                label: const Text(AppStrings.quickAdd),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _openTimer(context),
                icon: const Icon(Icons.timer_outlined),
                label: const Text(AppStrings.quickSession),
              ),
              FilledButton.tonalIcon(
                onPressed: () => context.read<NavigationController>().goTo(3),
                icon: const Icon(Icons.emoji_events_outlined),
                label: const Text(AppStrings.quickChallenges),
              ),
              FilledButton.tonalIcon(
                onPressed: () => context.read<NavigationController>().goTo(1),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text(AppStrings.quickSketchbook),
              ),
              FilledButton.tonalIcon(
                onPressed: () => context.read<NavigationController>().goTo(2),
                icon: const Icon(Icons.insights_outlined),
                label: const Text(AppStrings.quickProgress),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.appName)),
      body: body,
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Semantics(
        label: '$label: $value',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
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

class _FreezePromptCard extends StatelessWidget {
  const _FreezePromptCard({
    required this.date,
    required this.available,
    required this.onUse,
  });

  final String date;
  final int available;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.ac_unit, color: Color(0xFF4FA3D1)),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Text(
                  AppStrings.freezeMissedTitle(formatDateKey(date)),
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppStrings.freezeMissedBody(available),
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (available > 0) ...[
            const SizedBox(height: AppSpacing.s),
            FilledButton.tonalIcon(
              onPressed: onUse,
              icon: const Icon(Icons.ac_unit),
              label: const Text(AppStrings.freezeUseButton),
            ),
          ],
        ],
      ),
    );
  }
}

/// Small row of today's drawings.
class _TodayStrip extends StatefulWidget {
  const _TodayStrip({required this.date});

  final String date;

  @override
  State<_TodayStrip> createState() => _TodayStripState();
}

class _TodayStripState extends State<_TodayStrip> {
  Future<List<Drawing>>? _future;
  int _revision = -1;
  String? _loadedDate;

  @override
  Widget build(BuildContext context) {
    final DrawingsController controller = context.watch<DrawingsController>();
    if (_future == null ||
        _revision != controller.revision ||
        _loadedDate != widget.date) {
      _revision = controller.revision;
      _loadedDate = widget.date;
      _future = controller.repository.getByDate(widget.date);
    }

    return FutureBuilder<List<Drawing>>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<List<Drawing>> snapshot) {
        final List<Drawing> drawings = snapshot.data ?? const <Drawing>[];
        if (drawings.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: drawings.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(width: AppSpacing.s),
            itemBuilder: (BuildContext context, int index) {
              final Drawing drawing = drawings[index];
              return Semantics(
                button: true,
                label: drawing.title.isEmpty
                    ? AppStrings.untitled
                    : drawing.title,
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            DrawingDetailScreen(drawingId: drawing.id),
                      ),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 84,
                      height: 84,
                      child: DrawingImage(
                        relativePath:
                            drawing.thumbnailPath ?? drawing.imagePath,
                        cacheWidth: 200,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _RestPromptCard extends StatelessWidget {
  const _RestPromptCard({required this.onChoose});

  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bedtime_outlined, color: scheme.primary),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Text(
                  AppStrings.restPromptTitle,
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppStrings.restPromptBody,
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          FilledButton.tonalIcon(
            onPressed: onChoose,
            icon: const Icon(Icons.bedtime_outlined),
            label: const Text(AppStrings.restPromptButton),
          ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onOpen,
      child: Row(
        children: [
          Icon(Icons.timer, color: scheme.primary),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Text(
              AppStrings.timerHomeCard,
              style: textTheme.titleSmall,
            ),
          ),
          FilledButton.tonal(
            onPressed: onOpen,
            child: const Text(AppStrings.timerOpen),
          ),
        ],
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({required this.prompt, required this.onOpen});

  final Prompt prompt;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, color: scheme.primary),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Text(
                  AppStrings.promptCardTitle,
                  style: textTheme.titleMedium,
                ),
              ),
              if (prompt.isCompleted)
                Icon(Icons.check_circle, color: scheme.primary),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            prompt.text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppStrings.categoryLabel(prompt.category),
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.s),
          FilledButton.tonal(
            onPressed: onOpen,
            child: const Text(AppStrings.promptOpen),
          ),
        ],
      ),
    );
  }
}
