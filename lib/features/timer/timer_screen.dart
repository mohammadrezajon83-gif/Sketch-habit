import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/sessions/drawing_session.dart';
import '../../state/session_controller.dart';
import 'session_summary_screen.dart';

/// Start, pause, resume, stop and reset the drawing timer.
/// The time shown is always calculated from the saved start time.
class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  Timer? _ticker;
  int? _goalMinutes;
  bool _customChosen = false;
  String? _goalShownFor;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      _checkGoal();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _checkGoal() {
    final DrawingSession? session = context.read<SessionController>().active;
    final int? goal = session?.goalSeconds;
    if (session == null || goal == null) return;
    if (session.status != SessionStatus.running) return;
    if (_goalShownFor == session.id) return;
    if (session.elapsedSecondsAt(DateTime.now()) >= goal) {
      _goalShownFor = session.id;
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.timerGoalReached)),
      );
    }
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.saveError(error.toString()))),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) _showError(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _askCustomGoal() async {
    final TextEditingController input = TextEditingController(
      text: _customChosen && _goalMinutes != null ? '$_goalMinutes' : '',
    );
    final int? minutes = await showDialog<int>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text(AppStrings.timerCustomTitle),
          content: TextField(
            controller: input,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: AppStrings.timerCustomLabel,
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () {
                final int? value = int.tryParse(input.text.trim());
                if (value == null || value < 1 || value > 600) return;
                Navigator.of(dialogContext).pop(value);
              },
              child: const Text(AppStrings.timerCustomSet),
            ),
          ],
        );
      },
    );
    input.dispose();
    if (minutes == null || !mounted) return;
    setState(() {
      _goalMinutes = minutes;
      _customChosen = true;
    });
  }

  Future<void> _stop(SessionController controller) async {
    await _run(() async {
      final DrawingSession finished = await controller.stop();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) =>
              SessionSummaryScreen(sessionId: finished.id),
        ),
      );
    });
  }

  Future<void> _confirmReset(SessionController controller) async {
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text(AppStrings.timerResetTitle),
          content: const Text(AppStrings.timerResetMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(AppStrings.timerResetConfirm),
            ),
          ],
        );
      },
    );
    if (yes == true) {
      await _run(controller.reset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final SessionController controller = context.watch<SessionController>();
    final DrawingSession? session = controller.active;

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.timerTitle)),
      body: SafeArea(
        child: session == null
            ? _buildIdle(controller)
            : _buildActive(controller, session),
      ),
    );
  }

  Widget _buildIdle(SessionController controller) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        const SizedBox(height: AppSpacing.l),
        Icon(Icons.timer_outlined, size: 72, color: scheme.primary),
        const SizedBox(height: AppSpacing.l),
        Text(AppStrings.timerGoalTitle, style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.s),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.xs,
          children: [
            ChoiceChip(
              label: const Text(AppStrings.timerNoGoal),
              selected: _goalMinutes == null,
              onSelected: (bool _) => setState(() {
                _goalMinutes = null;
                _customChosen = false;
              }),
            ),
            for (final int minutes in timerPresetMinutes)
              ChoiceChip(
                label: Text(AppStrings.timerPreset(minutes)),
                selected: !_customChosen && _goalMinutes == minutes,
                onSelected: (bool _) => setState(() {
                  _goalMinutes = minutes;
                  _customChosen = false;
                }),
              ),
            ChoiceChip(
              label: Text(
                _customChosen && _goalMinutes != null
                    ? AppStrings.timerCustomChip(_goalMinutes!)
                    : AppStrings.timerCustom,
              ),
              selected: _customChosen,
              onSelected: (bool _) => _askCustomGoal(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton.icon(
          onPressed: _busy
              ? null
              : () => _run(
                    () => controller.start(
                      goalSeconds:
                          _goalMinutes == null ? null : _goalMinutes! * 60,
                    ),
                  ),
          icon: const Icon(Icons.play_arrow),
          label: const Text(AppStrings.timerStart),
        ),
        const SizedBox(height: AppSpacing.m),
        Text(
          AppStrings.timerBackgroundNote,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildActive(SessionController controller, DrawingSession session) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final int elapsed = session.elapsedSecondsAt(DateTime.now());
    final int? goal = session.goalSeconds;
    final bool paused = session.status == SessionStatus.paused;

    double? progress;
    String? goalLine;
    if (goal != null && goal > 0) {
      progress = elapsed >= goal ? 1.0 : elapsed / goal;
      final int left = goal - elapsed;
      goalLine = AppStrings.timerGoalLine(
        formatClock(goal),
        left > 0 ? formatClock(left) : '00:00',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        const SizedBox(height: AppSpacing.m),
        Center(
          child: SizedBox(
            width: 240,
            height: 240,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 240,
                  height: 240,
                  child: CircularProgressIndicator(
                    value: progress ?? 0,
                    strokeWidth: 10,
                    backgroundColor: scheme.onSurface.withAlpha(25),
                  ),
                ),
                Semantics(
                  label: '${AppStrings.timerTitle}: ${formatClock(elapsed)}',
                  child: Text(
                    formatClock(elapsed),
                    style: textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        Text(
          paused ? AppStrings.timerPaused : AppStrings.timerRunning,
          textAlign: TextAlign.center,
          style: textTheme.titleMedium,
        ),
        if (goalLine != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              goalLine,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _busy
                    ? null
                    : () => _run(paused ? controller.resume : controller.pause),
                icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                label: Text(
                  paused ? AppStrings.timerResume : AppStrings.timerPause,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.m),
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _stop(controller),
                icon: const Icon(Icons.stop),
                label: const Text(AppStrings.timerStop),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s),
        TextButton.icon(
          onPressed: _busy ? null : () => _confirmReset(controller),
          icon: const Icon(Icons.restart_alt),
          label: const Text(AppStrings.timerReset),
        ),
        const SizedBox(height: AppSpacing.m),
        Text(
          AppStrings.timerBackgroundNote,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
