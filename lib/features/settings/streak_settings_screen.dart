import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/strings/rest_error_text.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/freeze_repository.dart';
import '../../domain/stats/stats_helpers.dart';
import '../../domain/streak/freeze_rules.dart';
import '../../domain/streak/rest_day_rules.dart';
import '../../state/streak_controller.dart';
import '../home/freeze_actions.dart';

/// Rules, this week's rest day and Streak Freezes.
class StreakSettingsScreen extends StatefulWidget {
  const StreakSettingsScreen({super.key});

  @override
  State<StreakSettingsScreen> createState() => _StreakSettingsScreenState();
}

class _StreakSettingsScreenState extends State<StreakSettingsScreen> {
  bool _loaded = false;
  String? _error;
  FreezeStatus? _status;
  String? _restDate;
  String _today = todayKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final StreakController controller = context.read<StreakController>();
    try {
      final String today = controller.summary?.today ?? todayKey();
      final FreezeStatus status = await controller.freezeRepository.status();
      final String? rest = await controller.settingsRepository
          .getRestDateForWeek(weekStartKey(today));
      if (!mounted) return;
      setState(() {
        _today = today;
        _status = status;
        _restDate = rest;
        _loaded = true;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loaded = true;
      });
    }
  }

  String _dayLabel(String date) {
    return '${AppStrings.weekdaysLong[weekdayOfKey(date) - 1]}, '
        '${formatDateKey(date)}';
  }

  Future<void> _chooseRest(String date) async {
    final StreakController controller = context.read<StreakController>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String label = _dayLabel(date);

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text(AppStrings.restConfirmTitle),
          content: Text(AppStrings.restConfirmMessage(label)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(AppStrings.restConfirmAction),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    try {
      await controller.chooseRestDay(date);
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.restChosenSnack(label))),
      );
    } on RestDayException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeRestError(e))));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.saveError(e.toString()))),
      );
    }
    await _load();
  }

  Future<void> _protectDay() async {
    final StreakController controller = context.read<StreakController>();
    final String today = controller.summary?.today ?? todayKey();
    final String oldest = addDaysToKey(today, -FreezeRules.recoveryWindowDays);
    final String newest = addDaysToKey(today, 1);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: dateFromKey(today),
      firstDate: dateFromKey(oldest),
      lastDate: dateFromKey(newest),
    );
    if (picked == null || !mounted) return;

    final bool used = await confirmAndUseFreeze(context, dateKeyFromDate(picked));
    if (used && mounted) {
      await _load();
    }
  }

  Widget _bullet(String text, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6, right: 8),
            child: Icon(Icons.circle, size: 6),
          ),
          Expanded(child: Text(text, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }

  Widget _buildRestCard(TextTheme textTheme, ColorScheme scheme) {
    final String? chosen = _restDate;
    final String weekStart = weekStartKey(_today);
    final String nextWeek = addDaysToKey(weekStart, 7);

    // Days still available this week: today until Sunday.
    final List<String> options = <String>[];
    for (int i = 0; i < 7; i++) {
      final String day = addDaysToKey(_today, i);
      if (weekStartKey(day) != weekStart) break;
      options.add(day);
    }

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
                  AppStrings.restThisWeekTitle,
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            AppStrings.restExplain,
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          if (chosen != null) ...[
            Text(
              AppStrings.restChosen(_dayLabel(chosen)),
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Icon(Icons.lock_outline, size: 16, color: scheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    AppStrings.restLockedUntil(_dayLabel(nextWeek)),
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Text(AppStrings.restNotChosen, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              AppStrings.restPickHint,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.xs,
              children: [
                for (final String day in options)
                  ActionChip(
                    label: Text(
                      '${AppStrings.weekdaysShort[weekdayOfKey(day) - 1]} '
                      '${int.parse(day.substring(8, 10))}',
                    ),
                    onPressed: () => _chooseRest(day),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final FreezeStatus? status = _status;

    Widget body;
    if (!_loaded) {
      body = Center(
        child: Text(AppStrings.homeLoading, style: textTheme.bodyMedium),
      );
    } else if (_error != null || status == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Text(_error ?? AppStrings.homeError, textAlign: TextAlign.center),
        ),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          // ----- rules -----
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.rulesTitle, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s),
                for (final String rule in AppStrings.streakRules)
                  _bullet(rule, textTheme),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),

          // ----- rest day -----
          _buildRestCard(textTheme, scheme),
          const SizedBox(height: AppSpacing.m),

          // ----- freezes -----
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.ac_unit, color: Color(0xFF4FA3D1)),
                    const SizedBox(width: AppSpacing.s),
                    Expanded(
                      child: Text(
                        AppStrings.freezeTitle,
                        style: textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s),
                Text(
                  AppStrings.freezeAvailable(status.available),
                  style: textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppStrings.freezeLimitLine(
                    status.maxStored,
                    status.bonusUnlocked,
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  AppStrings.freezeEarnedInfo(status.earnedCount),
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.m),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: status.available > 0 ? _protectDay : null,
                    icon: const Icon(Icons.ac_unit),
                    label: const Text(AppStrings.freezeProtectButton),
                  ),
                ),
                const Divider(height: AppSpacing.xl),
                Text(AppStrings.freezeRulesTitle, style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.s),
                for (final String line in AppStrings.freezeRulesLines(
                  start: FreezeRules.startingFreezes,
                  every: FreezeRules.earnEveryStreakDays,
                  baseMax: FreezeRules.baseMaxFreezes,
                  bonusMax: FreezeRules.bonusMaxFreezes,
                  bonusDays: FreezeRules.bonusUnlockStreakDays,
                  window: FreezeRules.recoveryWindowDays,
                ))
                  _bullet(line, textTheme),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),

          // ----- history -----
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.freezeHistoryTitle, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s),
                if (status.usedDates.isEmpty)
                  Text(AppStrings.freezeHistoryEmpty, style: textTheme.bodyMedium)
                else
                  for (final String date in status.usedDates.take(30))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.ac_unit,
                            size: 16,
                            color: Color(0xFF4FA3D1),
                          ),
                          const SizedBox(width: AppSpacing.s),
                          Text(formatDateKey(date), style: textTheme.bodyMedium),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.streakSettingsTitle)),
      body: body,
    );
  }
}
