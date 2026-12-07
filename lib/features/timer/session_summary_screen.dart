import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/models/drawing.dart';
import '../../domain/sessions/drawing_session.dart';
import '../../state/drawings_controller.dart';
import '../../state/mood_controller.dart';
import '../../state/session_controller.dart';
import '../common/drawing_picker_screen.dart';
import '../mood/mood_picker.dart';
import '../sketchbook/add_edit_drawing_screen.dart';
import '../sketchbook/drawing_detail_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';

/// Shown when a session ends: fix the time, add notes, attach drawings.
class SessionSummaryScreen extends StatefulWidget {
  const SessionSummaryScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  State<SessionSummaryScreen> createState() => _SessionSummaryScreenState();
}

class _SessionSummaryScreenState extends State<SessionSummaryScreen> {
  final TextEditingController _minutes = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  DrawingSession? _session;
  List<Drawing> _drawings = <Drawing>[];
  bool _loaded = false;
  bool _saving = false;
  String? _error;
  String? _mood;
  int? _energy;

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  @override
  void dispose() {
    _minutes.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load({bool first = false}) async {
    final SessionController controller = context.read<SessionController>();
    try {
      final DrawingSession? session =
          await controller.repository.getById(widget.sessionId);
      final List<Drawing> drawings =
          await controller.repository.getDrawings(widget.sessionId);
      if (!mounted) return;
      setState(() {
        _session = session;
        _drawings = drawings;
        _loaded = true;
        if (first && session != null) {
          _minutes.text = '${(session.durationSeconds / 60).round()}';
          _notes.text = session.notes;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loaded = true;
      });
    }
  }

  Future<void> _addNew() async {
    final DrawingSession? session = _session;
    if (session == null) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => AddEditDrawingScreen(
          initialDate: session.activityDate,
          sessionId: session.id,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _attach() async {
    final DrawingSession? session = _session;
    if (session == null) return;
    final SessionController controller = context.read<SessionController>();
    final DrawingsController drawings = context.read<DrawingsController>();
    final List<String>? chosen = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute<List<String>>(
        builder: (BuildContext context) => DrawingPickerScreen(
          title: AppStrings.pickerAttachTitle,
          initialSelected: _drawings.map((Drawing d) => d.id).toSet(),
          onlyDate: session.activityDate,
        ),
      ),
    );
    if (chosen == null) return;
    try {
      await controller.attachDrawings(session.id, chosen);
      await drawings.reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.saveError(e.toString()))),
        );
      }
    }
    if (mounted) await _load();
  }

  Future<void> _save() async {
    final DrawingSession? session = _session;
    if (session == null || _saving) return;
    final SessionController controller = context.read<SessionController>();
    final MoodController moodController = context.read<MoodController>();
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    int minutes = int.tryParse(_minutes.text.trim()) ?? 0;
    if (minutes < 0) minutes = 0;
    if (minutes > 1440) minutes = 1440;

    setState(() => _saving = true);
    try {
      await controller.saveSummary(
        session.id,
        durationSeconds: minutes * 60,
        notes: _notes.text.trim(),
      );
      await moodController.saveForSession(
        sessionId: session.id,
        activityDate: session.activityDate,
        mood: _mood,
        energy: _energy,
      );
      messenger.showSnackBar(const SnackBar(content: Text(AppStrings.summarySaved)));
      navigator.pop();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.saveError(e.toString()))),
      );
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final DrawingSession? session = _session;

    Widget body;
    if (!_loaded) {
      body = Center(child: Text(AppStrings.homeLoading, style: textTheme.bodyMedium));
    } else if (_error != null || session == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Text(_error ?? AppStrings.notFound, textAlign: TextAlign.center),
        ),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          Icon(Icons.check_circle, size: 56, color: scheme.primary),
          const SizedBox(height: AppSpacing.s),
          Text(
            AppStrings.summaryTime(formatClock(session.durationSeconds)),
            textAlign: TextAlign.center,
            style: textTheme.titleLarge,
          ),
          Text(
            formatDateKey(session.activityDate),
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.l),
          TextField(
            controller: _minutes,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: AppStrings.summaryDuration,
              helperText: AppStrings.summaryDurationHelp,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          TextField(
            controller: _notes,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: AppStrings.summaryNotes,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Text(AppStrings.summaryDrawings, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          if (_drawings.isEmpty)
            Text(AppStrings.summaryNoDrawings, style: textTheme.bodyMedium)
          else
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _drawings.length,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(width: AppSpacing.s),
                itemBuilder: (BuildContext context, int index) {
                  final Drawing drawing = _drawings[index];
                  return Semantics(
                    button: true,
                    label: drawing.title.isEmpty
                        ? AppStrings.untitled
                        : drawing.title,
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              DrawingDetailScreen(drawingId: drawing.id),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 92,
                          height: 92,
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
            ),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.s,
            children: [
              FilledButton.tonalIcon(
                onPressed: _addNew,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text(AppStrings.summaryAddNew),
              ),
              FilledButton.tonalIcon(
                onPressed: _attach,
                icon: const Icon(Icons.attach_file),
                label: const Text(AppStrings.summaryAttach),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          MoodPicker(
            mood: _mood,
            energy: _energy,
            onMoodChanged: (String? v) => setState(() => _mood = v),
            onEnergyChanged: (int? v) => setState(() => _energy = v),
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? AppStrings.saving : AppStrings.summaryDone),
          ),
          const SizedBox(height: AppSpacing.l),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.summaryTitle)),
      body: body,
    );
  }
}
