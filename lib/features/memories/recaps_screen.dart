import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/memories_repository.dart';
import '../../domain/achievements/achievement_defs.dart';
import '../../domain/memories/memory_models.dart';
import '../../domain/models/drawing.dart';
import '../../domain/stats/stats_helpers.dart';
import '../achievements/widgets/achievement_badge.dart';
import '../../services/annual_book_builder.dart';
import '../common/drawing_picker_screen.dart';
import '../data/data_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';

/// All months that have drawings, with their review state.
class RecapsScreen extends StatefulWidget {
  const RecapsScreen({super.key});

  @override
  State<RecapsScreen> createState() => _RecapsScreenState();
}

class _RecapsScreenState extends State<RecapsScreen> {
  Future<List<RecapSummary>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = context.read<MemoriesRepository>().recapMonths();
  }

  @override
  Widget build(BuildContext context) {
    final String thisMonth = monthKeyOf(todayKey());
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.recapsTitle)),
      body: FutureBuilder<List<RecapSummary>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<RecapSummary>> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final List<RecapSummary> months = snap.data ?? const <RecapSummary>[];
          if (months.isEmpty) {
            return const ComingSoonView(
              icon: Icons.auto_stories_outlined,
              title: AppStrings.recapsTitle,
              message: AppStrings.recapsEmpty,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.m),
            itemCount: months.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: AppSpacing.s),
            itemBuilder: (BuildContext context, int index) {
              final RecapSummary m = months[index];
              final String status = m.monthKey == thisMonth
                  ? AppStrings.recapInProgress
                  : (m.finalized ? AppStrings.recapFinal : AppStrings.recapDraft);
              return AppCard(
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) =>
                          RecapDetailScreen(monthKey: m.monthKey),
                    ),
                  );
                  if (mounted) setState(_load);
                },
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(monthLabelOf(m.monthKey), style: textTheme.titleMedium),
                          Text(
                            m.drawings == 1 ? '1 drawing' : '${m.drawings} drawings',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Chip(label: Text(status)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class RecapDetailScreen extends StatefulWidget {
  const RecapDetailScreen({super.key, required this.monthKey});

  final String monthKey;

  @override
  State<RecapDetailScreen> createState() => _RecapDetailScreenState();
}

class _RecapDetailScreenState extends State<RecapDetailScreen> {
  Future<MonthRecap>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = context.read<MemoriesRepository>().loadRecap(widget.monthKey);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) setState(_load);
    } catch (e) {
      if (mounted) _toast(e is StateError ? e.message : AppStrings.saveError('$e'));
    }
  }

  Future<void> _exportPdf(MonthRecap recap) async {
    final AnnualBookBuilder builder = context.read<AnnualBookBuilder>();
    final Directory temp = await getTemporaryDirectory();
    if (!mounted) return;
    try {
      final File? file = await runWithProgress<File>(
        context,
        AppStrings.dataWorkingExport,
        () => builder.buildRecap(recap, temp),
      );
      if (file != null) await shareFile(file, subject: monthLabelOf(recap.monthKey));
    } catch (e) {
      if (mounted) _toast(AppStrings.saveError('$e'));
    }
  }

  Future<void> _choose(MonthRecap recap) async {
    final MemoriesRepository repo = context.read<MemoriesRepository>();
    final List<String>? chosen = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute<List<String>>(
        builder: (BuildContext context) => DrawingPickerScreen(
          title: AppStrings.recapChooseTitle,
          initialSelected: recap.highlights.map((Drawing d) => d.id).toSet(),
          loader: () => repo.monthDrawings(widget.monthKey),
        ),
      ),
    );
    if (chosen == null) return;
    if (chosen.length > MemoriesRepository.maxHighlights && mounted) {
      _toast(AppStrings.recapTooMany);
    }
    await _guard(() => repo.saveHighlights(widget.monthKey, chosen));
  }

  @override
  Widget build(BuildContext context) {
    final MemoriesRepository repo = context.read<MemoriesRepository>();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isCurrent = widget.monthKey == monthKeyOf(todayKey());

    return Scaffold(
      appBar: AppBar(title: Text(monthLabelOf(widget.monthKey))),
      body: FutureBuilder<MonthRecap>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<MonthRecap> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || snap.data == null) {
            return Center(child: Text('${snap.error}'));
          }
          final MonthRecap r = snap.data!;
          if (r.totalDrawings == 0) {
            return const ComingSoonView(
              icon: Icons.auto_stories_outlined,
              title: AppStrings.recapNoData,
              message: '',
            );
          }

          final List<(String, String)> stats = <(String, String)>[
            (AppStrings.recapStatDrawings, '${r.totalDrawings}'),
            (AppStrings.recapStatDays, '${r.activeDays}'),
            (AppStrings.recapStatTime, AppStrings.durationLabel(r.hours * 60)),
            (AppStrings.recapStatStreak, '${r.longestStreak}'),
          ];

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.m),
            children: [
              Wrap(
                spacing: AppSpacing.s,
                children: [
                  Chip(
                    label: Text(
                      isCurrent
                          ? AppStrings.recapInProgress
                          : (r.isFinal ? AppStrings.recapFinal : AppStrings.recapDraft),
                    ),
                  ),
                ],
              ),
              if (!isCurrent)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    r.isFinal ? AppStrings.recapFinalNote : AppStrings.recapDraftNote,
                    style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              const SizedBox(height: AppSpacing.m),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  final double w = (c.maxWidth - AppSpacing.m) / 2;
                  return Wrap(
                    spacing: AppSpacing.m,
                    runSpacing: AppSpacing.m,
                    children: [
                      for (final (String, String) s in stats)
                        SizedBox(
                          width: w,
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.$2,
                                  style: textTheme.headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  s.$1,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.l),
              Text(AppStrings.recapHighlights, style: textTheme.titleMedium),
              if (!r.highlightsChosen)
                Text(
                  AppStrings.recapSuggested,
                  style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              const SizedBox(height: AppSpacing.s),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
                itemCount: r.highlights.length,
                itemBuilder: (BuildContext context, int i) => ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: DrawingImage(
                    relativePath:
                        r.highlights[i].thumbnailPath ?? r.highlights[i].imagePath,
                    cacheWidth: 360,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              Wrap(
                spacing: AppSpacing.s,
                children: [
                  if (!r.isFinal)
                    FilledButton.tonalIcon(
                      onPressed: () => _choose(r),
                      icon: const Icon(Icons.collections_outlined),
                      label: const Text(AppStrings.recapChoose),
                    ),
                  if (!isCurrent && !r.isFinal)
                    FilledButton.icon(
                      onPressed: () =>
                          _guard(() => repo.finalizeRecap(widget.monthKey)),
                      icon: const Icon(Icons.check),
                      label: const Text(AppStrings.recapFinalize),
                    ),
                  if (r.isFinal)
                    OutlinedButton.icon(
                      onPressed: () =>
                          _guard(() => repo.reopenRecap(widget.monthKey)),
                      icon: const Icon(Icons.lock_open),
                      label: const Text(AppStrings.recapReopen),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.s),
              OutlinedButton.icon(
                onPressed: () => _exportPdf(r),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text(AppStrings.dataExportRecap),
              ),
              if (r.topCategories.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.l),
                Text(AppStrings.recapTop, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.s,
                  children: [
                    for (final CategoryTotal c in r.topCategories)
                      Chip(label: Text('${AppStrings.categoryLabel(c.category)} · ${c.count}')),
                  ],
                ),
              ],
              if (r.favorites.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.l),
                Text(AppStrings.recapFavorites, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s),
                SizedBox(
                  height: 84,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: r.favorites.length,
                    separatorBuilder: (BuildContext context, int i) =>
                        const SizedBox(width: AppSpacing.s),
                    itemBuilder: (BuildContext context, int i) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 84,
                        height: 84,
                        child: DrawingImage(
                          relativePath: r.favorites[i].thumbnailPath ??
                              r.favorites[i].imagePath,
                          cacheWidth: 200,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (r.milestones.isNotEmpty || r.challengesCompleted > 0) ...[
                const SizedBox(height: AppSpacing.l),
                Text(AppStrings.recapMilestones, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s),
                for (final MilestoneItem m in r.milestones)
                  _MilestoneRow(item: m),
                if (r.challengesCompleted > 0)
                  Text(
                    AppStrings.recapChallenges(r.challengesCompleted),
                    style: textTheme.bodyMedium,
                  ),
              ],
              const SizedBox(height: AppSpacing.xl),
            ],
          );
        },
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({required this.item});

  final MilestoneItem item;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    AchievementDef? def;
    for (final AchievementDef d in allAchievements) {
      if (d.id == item.achievementId) def = d;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s),
      child: Row(
        children: [
          if (def != null)
            AchievementBadge(def: def, unlocked: true, size: 44)
          else
            const Icon(Icons.emoji_events),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.achievementTitle(item.achievementId),
                    style: textTheme.titleSmall),
                Text(formatDateKey(item.unlockedAt.substring(0, 10)),
                    style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
