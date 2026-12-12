import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../services/reminder_service.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  ReminderSettings? _settings;
  String? _error;
  final TextEditingController _message = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final ReminderSettings s = await context.read<ReminderService>().load();
      if (!mounted) return;
      setState(() {
        _settings = s;
        _message.text = s.message;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save(ReminderSettings next) async {
    final ReminderService service = context.read<ReminderService>();
    try {
      await service.save(next);
      if (mounted) setState(() => _settings = next);
    } catch (e) {
      if (mounted) _toast(AppStrings.saveError('$e'));
    }
  }

  Future<void> _toggle(bool on) async {
    final ReminderService service = context.read<ReminderService>();
    if (!on) {
      await _save(_settings!.copyWith(enabled: false));
      return;
    }
    try {
      final bool allowed = await service.enable();
      if (!mounted) return;
      if (!allowed) {
        _toast(AppStrings.remindersDenied);
        return;
      }
      await _load();
    } catch (e) {
      if (mounted) _toast(AppStrings.saveError('$e'));
    }
  }

  Future<void> _toggleTimer(bool on) async {
    final ReminderService service = context.read<ReminderService>();
    if (on) {
      try {
        final bool allowed = await service.gateway.requestPermission();
        if (!mounted) return;
        if (!allowed) {
          _toast(AppStrings.remindersDenied);
          return;
        }
      } catch (e) {
        if (mounted) _toast(AppStrings.saveError('$e'));
        return;
      }
    }
    await _save(_settings!.copyWith(timerNotification: on));
  }

  Future<void> _pickTime() async {
    final ReminderSettings s = _settings!;
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.hour, minute: s.minute),
    );
    if (picked == null || !mounted) return;
    await _save(s.copyWith(hour: picked.hour, minute: picked.minute));
  }

  Future<void> _test() async {
    final ReminderService service = context.read<ReminderService>();
    try {
      final bool allowed = await service.gateway.requestPermission();
      if (!mounted) return;
      if (!allowed) {
        _toast(AppStrings.remindersDenied);
        return;
      }
      await service.sendTest();
    } catch (e) {
      if (mounted) _toast(AppStrings.saveError('$e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ReminderSettings? s = _settings;

    Widget body;
    if (_error != null) {
      body = Center(child: Text(_error!));
    } else if (s == null) {
      body = Center(child: Text(AppStrings.homeLoading, style: textTheme.bodyMedium));
    } else {
      final String time =
          '${s.hour.toString().padLeft(2, '0')}:${s.minute.toString().padLeft(2, '0')}';
      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(AppStrings.remindersEnable),
                  subtitle: const Text(AppStrings.remindersEnableHelp),
                  value: s.enabled,
                  onChanged: _toggle,
                ),
                if (s.enabled) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.access_time),
                    title: const Text(AppStrings.remindersTime),
                    subtitle: Text(time),
                    onTap: _pickTime,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(AppStrings.remindersDays, style: textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.s,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (int d = 1; d <= 7; d++)
                        FilterChip(
                          label: Text(AppStrings.weekdaysShort[d - 1]),
                          selected: s.days.contains(d),
                          onSelected: (bool on) {
                            final Set<int> next = <int>{...s.days};
                            if (on) {
                              next.add(d);
                            } else {
                              next.remove(d);
                            }
                            _save(s.copyWith(days: next));
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.m),
                  TextField(
                    controller: _message,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: AppStrings.remindersMessage,
                      helperText: AppStrings.remindersMessageHelp,
                      helperMaxLines: 3,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () async {
                        await _save(s.copyWith(message: _message.text));
                        if (mounted) _toast(AppStrings.remindersMessageSaved);
                      },
                      child: const Text(AppStrings.remindersSaveMessage),
                    ),
                  ),
                  Text(
                    AppStrings.remindersSkipNote,
                    style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(AppStrings.remindersTimerAlert),
                  subtitle: const Text(AppStrings.remindersTimerHelp),
                  value: s.timerNotification,
                  onChanged: _toggleTimer,
                ),
                const SizedBox(height: AppSpacing.s),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _test,
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text(AppStrings.remindersTest),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.remindersTitle)),
      body: body,
    );
  }
}
