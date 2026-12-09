import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/memories_repository.dart';
import '../../domain/achievements/achievement_defs.dart';
import '../../domain/memories/memory_models.dart';
import '../../domain/models/drawing.dart';
import '../achievements/widgets/achievement_badge.dart';
import '../sketchbook/drawing_detail_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';

/// Your whole art journey, month by month: drawings, milestones and your
/// own events. Each month loads only when you scroll to it.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  Future<List<String>>? _future;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = context.read<MemoriesRepository>().timelineMonths();
  }

  void _refresh() => setState(() {
        _version += 1;
        _load();
      });

  Future<void> _addEvent() async {
    final bool? saved = await showEventDialog(context);
    if (saved == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.timelineTitle),
        actions: [
          IconButton(
            tooltip: AppStrings.timelineAddEvent,
            icon: const Icon(Icons.add),
            onPressed: _addEvent,
          ),
        ],
      ),
      body: FutureBuilder<List<String>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<String>> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final List<String> months = snap.data ?? const <String>[];
          if (months.isEmpty) {
            return const ComingSoonView(
              icon: Icons.timeline,
              title: AppStrings.timelineTitle,
              message: AppStrings.timelineEmpty,
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.m),
            itemCount: months.length,
            itemBuilder: (BuildContext context, int index) => _MonthSection(
              key: ValueKey<String>('${months[index]}#$_version'),
              monthKey: months[index],
              onChanged: _refresh,
            ),
          );
        },
      ),
    );
  }
}

class _MonthSection extends StatefulWidget {
  const _MonthSection({super.key, required this.monthKey, required this.onChanged});

  final String monthKey;
  final VoidCallback onChanged;

  @override
  State<_MonthSection> createState() => _MonthSectionState();
}

class _MonthSectionState extends State<_MonthSection> {
  Future<TimelineMonth>? _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<MemoriesRepository>().loadTimelineMonth(widget.monthKey);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.m),
      child: FutureBuilder<TimelineMonth>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<TimelineMonth> snap) {
          final TimelineMonth? m = snap.data;
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(monthLabelOf(widget.monthKey), style: textTheme.titleLarge),
                if (m == null)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.m),
                    child: Text(AppStrings.homeLoading),
                  )
                else ...[
                  if (m.drawings.isNotEmpty)
                    Text(
                      AppStrings.timelineSummary(m.drawings.length, m.activeDays),
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  for (final ArtEvent e in m.events)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.flag, color: scheme.primary),
                      title: Text(e.title),
                      subtitle: Text(
                        e.notes.isEmpty
                            ? formatDateKey(e.date)
                            : '${formatDateKey(e.date)} · ${e.notes}',
                      ),
                      onTap: () async {
                        final bool? changed = await showEventDialog(context, existing: e);
                        if (changed == true && mounted) widget.onChanged();
                      },
                    ),
                  for (final MilestoneItem item in m.milestones)
                    _Milestone(item: item),
                  if (m.drawings.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final Drawing d in m.drawings.take(24))
                          Semantics(
                            button: true,
                            label: d.title.isEmpty ? AppStrings.untitled : d.title,
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (BuildContext context) =>
                                      DrawingDetailScreen(drawingId: d.id),
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 64,
                                  height: 64,
                                  child: DrawingImage(
                                    relativePath: d.thumbnailPath ?? d.imagePath,
                                    cacheWidth: 160,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (m.drawings.length > 24)
                          SizedBox(
                            height: 64,
                            child: Center(
                              child: Text(AppStrings.timelineMore(m.drawings.length - 24)),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Milestone extends StatelessWidget {
  const _Milestone({required this.item});

  final MilestoneItem item;

  @override
  Widget build(BuildContext context) {
    AchievementDef? def;
    for (final AchievementDef d in allAchievements) {
      if (d.id == item.achievementId) def = d;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          if (def != null)
            AchievementBadge(def: def, unlocked: true, size: 40)
          else
            const Icon(Icons.emoji_events),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Text(
              '${AppStrings.achievementTitle(item.achievementId)} · '
              '${formatDateKey(item.unlockedAt.substring(0, 10))}',
            ),
          ),
        ],
      ),
    );
  }
}

/// Add or edit one of your own art events. Returns true when something changed.
Future<bool?> showEventDialog(BuildContext context, {ArtEvent? existing}) {
  final MemoriesRepository repo = context.read<MemoriesRepository>();
  final TextEditingController title = TextEditingController(text: existing?.title ?? '');
  final TextEditingController notes = TextEditingController(text: existing?.notes ?? '');
  String date = existing?.date ?? todayKey();

  return showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialog) {
          return AlertDialog(
            title: Text(existing == null
                ? AppStrings.timelineAddEvent
                : AppStrings.timelineEditEvent),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: AppStrings.timelineEventTitle,
                    ),
                  ),
                  TextField(
                    controller: notes,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: AppStrings.timelineEventNotes,
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today_outlined),
                    title: const Text(AppStrings.timelineEventDate),
                    subtitle: Text(formatDateKey(date)),
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: dateFromKey(date),
                        firstDate: DateTime(1990),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setDialog(() => date = dateKeyFromDate(picked));
                    },
                  ),
                ],
              ),
            ),
            actions: [
              if (existing != null)
                TextButton(
                  onPressed: () async {
                    await repo.deleteEvent(existing.id);
                    if (dialogContext.mounted) Navigator.of(dialogContext).pop(true);
                  },
                  child: const Text(AppStrings.detailDelete),
                ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text(AppStrings.cancel),
              ),
              FilledButton(
                onPressed: () async {
                  if (title.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text(AppStrings.timelineEventRequired)),
                    );
                    return;
                  }
                  if (existing == null) {
                    await repo.addEvent(date: date, title: title.text, notes: notes.text);
                  } else {
                    await repo.updateEvent(
                      existing.id,
                      date: date,
                      title: title.text,
                      notes: notes.text,
                    );
                  }
                  if (dialogContext.mounted) Navigator.of(dialogContext).pop(true);
                },
                child: const Text(AppStrings.save),
              ),
            ],
          );
        },
      );
    },
  );
}
