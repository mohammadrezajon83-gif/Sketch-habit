import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/freeze_repository.dart';
import '../../state/streak_controller.dart';
import '../home/freeze_actions.dart';

/// Rules explanation, weekly rest days, rest policy and Streak Freezes.
class StreakSettingsScreen extends StatefulWidget {
  const StreakSettingsScreen({super.key});

  @override
  State<StreakSettingsScreen> createState() => _StreakSettingsScreenState();
}

class _StreakSettingsScreenState extends State<StreakSettingsScreen> {
  bool _loaded = false;
  String? _error;
  Set<int> _rest = <int>{};
  bool _restPreserves = true;
  FreezeStatus? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final StreakController controller = context.read<StreakController>();
    try {
      final Set<int> rest = await controller.settingsRepository.getRestWeekdays();
      final bool preserves =
          await controller.settingsRepository.getRestPreservesStreak();
      final FreezeStatus status = await controller.freezeRepository.status();
      if (!mounted) return;
      setState(() {
        _rest = rest;
        _restPreserves = preserves;
        _status = status;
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

  Future<void> _run(Future<void> Function() action) async {
    final StreakController controller = context.read<StreakController>();
    try {
      await action();
      await controller.refresh();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.saveError(e.toString()))),
      );
    }
  }

  Future<void> _protectDay() async {
    final StreakController controller = context.read<StreakController>();
    final FreezeStatus? status = _status;
    if (status == null) return;

    final String today = controller.summary?.today ?? todayKey();
    final String oldest = addDaysToKey(today, -status.settings.recoveryWindowDays);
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
      final FreezeSettings settings = status.settings;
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
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 6, right: 8),
                          child: Icon(Icons.circle, size: 6),
                        ),
                        Expanded(child: Text(rule, style: textTheme.bodyMedium)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),

          // ----- rest days -----
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.restDaysTitle, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppStrings.restDaysExplain,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
                Wrap(
                  spacing: AppSpacing.s,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (int weekday = 1; weekday <= 7; weekday++)
                      FilterChip(
                        label: Text(AppStrings.weekdaysShort[weekday - 1]),
                        selected: _rest.contains(weekday),
                        onSelected: (bool value) => _run(
                          () => context
                              .read<StreakController>()
                              .settingsRepository
                              .setRestWeekday(weekday, value),
                        ),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(AppStrings.restPolicyTitle),
                  subtitle: Text(
                    _restPreserves
                        ? AppStrings.restPolicyOn
                        : AppStrings.restPolicyOff,
                  ),
                  value: _restPreserves,
                  onChanged: (bool value) => _run(
                    () => context
                        .read<StreakController>()
                        .settingsRepository
                        .setRestPreservesStreak(value),
                  ),
                ),
              ],
            ),
          ),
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
                  AppStrings.freezeEarnedInfo(status.earnedCount),
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
                Text(AppStrings.freezeExplain, style: textTheme.bodyMedium),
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
                _Stepper(
                  label: AppStrings.freezeSettingInitial,
                  value: settings.initialFreezes,
                  min: 0,
                  max: 20,
                  onChanged: (int v) => _saveSettings(
                    settings.copyWith(initialFreezes: v),
                  ),
                ),
                _Stepper(
                  label: AppStrings.freezeSettingMax,
                  value: settings.maxStoredFreezes,
                  min: 0,
                  max: 20,
                  onChanged: (int v) => _saveSettings(
                    settings.copyWith(maxStoredFreezes: v),
                  ),
                ),
                _Stepper(
                  label: AppStrings.freezeSettingWindow,
                  value: settings.recoveryWindowDays,
                  min: 0,
                  max: 7,
                  onChanged: (int v) => _saveSettings(
                    settings.copyWith(recoveryWindowDays: v),
                  ),
                ),
                _Stepper(
                  label: AppStrings.freezeSettingEarn,
                  value: settings.earnEveryStreakDays,
                  min: 0,
                  max: 60,
                  zeroText: AppStrings.freezeEarnOff,
                  onChanged: (int v) => _saveSettings(
                    settings.copyWith(earnEveryStreakDays: v),
                  ),
                ),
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

  Future<void> _saveSettings(FreezeSettings settings) {
    return _run(
      () => context.read<StreakController>().freezeRepository.saveSettings(settings),
    );
  }
}

/// Label with minus / plus buttons.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.zeroText,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final String? zeroText;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String shown = (value == 0 && zeroText != null) ? zeroText! : '$value';
    return Row(
      children: [
        Expanded(child: Text(label, style: textTheme.bodyMedium)),
        IconButton(
          tooltip: '$label -',
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        SizedBox(
          width: 40,
          child: Text(
            shown,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: '$label +',
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}
