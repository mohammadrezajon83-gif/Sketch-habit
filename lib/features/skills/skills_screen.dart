import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/skill_repository.dart';
import '../../domain/skills/skill_stat.dart';
import '../../state/drawings_controller.dart';
import '../../state/rewards_controller.dart';
import 'skill_detail_screen.dart';

String skillTimeText(double minutes) => AppStrings.durationLabel(minutes);

/// One card per skill: Practice Activity (counted) and Self-Assessed
/// Confidence (the user's own rating).
class SkillsScreen extends StatefulWidget {
  const SkillsScreen({super.key});

  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen> {
  Future<List<SkillStat>>? _future;
  int _revision = -1;

  void _reload() {
    _future = context.read<SkillRepository>().loadStats();
  }

  @override
  Widget build(BuildContext context) {
    final int revision = context.watch<DrawingsController>().revision;
    // Also reload when rewards change (sessions, challenges...).
    context.watch<RewardsController>();
    if (_future == null || _revision != revision) {
      _revision = revision;
      _reload();
    }

    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.skillsTitle)),
      body: FutureBuilder<List<SkillStat>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<SkillStat>> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }
          final List<SkillStat> stats = snapshot.data ?? const <SkillStat>[];
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.m),
            itemCount: stats.length + 1,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: AppSpacing.s),
            itemBuilder: (BuildContext context, int index) {
              if (index == stats.length) {
                return Text(
                  '${AppStrings.skillsNote}\n${AppStrings.skillsTimeNote}',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                );
              }
              final SkillStat stat = stats[index];
              return AppCard(
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) =>
                          SkillDetailScreen(skillId: stat.skillId),
                    ),
                  );
                  if (mounted) setState(_reload);
                },
                child: _SkillSummary(stat: stat),
              );
            },
          );
        },
      ),
    );
  }
}

class _SkillSummary extends StatelessWidget {
  const _SkillSummary({required this.stat});

  final SkillStat stat;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final String practice = stat.drawings == 0
        ? AppStrings.skillsNever
        : '${AppStrings.skillsDrawings(stat.drawings)} · '
            '${AppStrings.skillsDays(stat.activeDays)} · '
            '${skillTimeText(stat.minutes)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.skillLabel(stat.skillId),
                style: textTheme.titleMedium,
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${AppStrings.skillsPracticeActivity}: $practice',
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        if (stat.lastDate != null)
          Text(
            AppStrings.skillsLast(formatDateKey(stat.lastDate!)),
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Text(
              '${AppStrings.skillsConfidence}: ',
              style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (stat.confidence == null)
              Text(AppStrings.skillsNotRated, style: textTheme.bodySmall)
            else
              for (int i = 1; i <= 5; i++)
                Icon(
                  i <= stat.confidence! ? Icons.star : Icons.star_border,
                  size: 16,
                  color: scheme.primary,
                ),
          ],
        ),
      ],
    );
  }
}
