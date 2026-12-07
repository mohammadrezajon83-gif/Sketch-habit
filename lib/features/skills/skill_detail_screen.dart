import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/skill_repository.dart';
import '../../domain/models/drawing.dart';
import '../../domain/skills/skill_stat.dart';
import '../sketchbook/drawing_detail_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';
import 'skills_screen.dart';

class _SkillBundle {
  const _SkillBundle(this.stat, this.drawings);

  final SkillStat stat;
  final List<Drawing> drawings;
}

class SkillDetailScreen extends StatefulWidget {
  const SkillDetailScreen({super.key, required this.skillId});

  final String skillId;

  @override
  State<SkillDetailScreen> createState() => _SkillDetailScreenState();
}

class _SkillDetailScreenState extends State<SkillDetailScreen> {
  Future<_SkillBundle>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final SkillRepository repo = context.read<SkillRepository>();
    _future = () async {
      final List<SkillStat> all = await repo.loadStats();
      final SkillStat stat = all.firstWhere(
        (SkillStat s) => s.skillId == widget.skillId,
        orElse: () => SkillStat(skillId: widget.skillId),
      );
      final List<Drawing> drawings = await repo.getRecentDrawings(widget.skillId);
      return _SkillBundle(stat, drawings);
    }();
  }

  Future<void> _setConfidence(int? value) async {
    final SkillRepository repo = context.read<SkillRepository>();
    try {
      await repo.setConfidence(widget.skillId, value);
      if (mounted) setState(_load);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.saveError(e.toString()))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.skillLabel(widget.skillId))),
      body: FutureBuilder<_SkillBundle>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_SkillBundle> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || snapshot.data == null) {
            return Center(child: Text('${snapshot.error}'));
          }
          final SkillStat stat = snapshot.data!.stat;
          final List<Drawing> drawings = snapshot.data!.drawings;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.m),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.skillsPracticeActivity,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.s),
                    if (stat.drawings == 0)
                      Text(AppStrings.skillsNever, style: textTheme.bodyMedium)
                    else ...[
                      Text(
                        AppStrings.skillsDrawings(stat.drawings),
                        style: textTheme.bodyMedium,
                      ),
                      Text(
                        AppStrings.skillsDays(stat.activeDays),
                        style: textTheme.bodyMedium,
                      ),
                      Text(skillTimeText(stat.minutes), style: textTheme.bodyMedium),
                      Text(
                        AppStrings.skillsRecent(stat.recentDrawings),
                        style: textTheme.bodyMedium,
                      ),
                      if (stat.lastDate != null)
                        Text(
                          AppStrings.skillsLast(formatDateKey(stat.lastDate!)),
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.skillsConfidence,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      AppStrings.skillsConfidenceHint,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    Wrap(
                      spacing: AppSpacing.s,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (int level = 1; level <= 5; level++)
                          ChoiceChip(
                            label: Text('$level'),
                            selected: stat.confidence == level,
                            onSelected: (bool selected) =>
                                _setConfidence(selected ? level : null),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      stat.confidence == null
                          ? AppStrings.skillsNotRated
                          : AppStrings.confidenceLabel(stat.confidence!),
                      style: textTheme.titleSmall,
                    ),
                    if (stat.confidence != null)
                      TextButton(
                        onPressed: () => _setConfidence(null),
                        child: const Text(AppStrings.skillsClear),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              Text(AppStrings.skillsRecentDrawings, style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s),
              if (drawings.isEmpty)
                Text(AppStrings.skillsNoDrawings, style: textTheme.bodyMedium)
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 130,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: drawings.length,
                  itemBuilder: (BuildContext context, int index) {
                    final Drawing drawing = drawings[index];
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
                          child: DrawingImage(
                            relativePath:
                                drawing.thumbnailPath ?? drawing.imagePath,
                            cacheWidth: 300,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: AppSpacing.xl),
            ],
          );
        },
      ),
    );
  }
}
