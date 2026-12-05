import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/streak_repository.dart';
import '../../domain/streak/streak_engine.dart';
import '../../state/streak_controller.dart';
import '../sketchbook/add_edit_drawing_screen.dart';

/// Simple Home for now. The full Home (calendar, quick actions) comes next.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _openAdd(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => const AddEditDrawingScreen(),
      ),
    );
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

      String message;
      if (result.activeToday) {
        message = AppStrings.homeMessageDone;
      } else if (result.currentStreak > 0) {
        message = AppStrings.homeMessageKeep;
      } else {
        message = AppStrings.homeMessageStart;
      }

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
