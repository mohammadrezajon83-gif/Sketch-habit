import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/memories_repository.dart';
import '../../domain/memories/memory_models.dart';
import '../../domain/models/drawing.dart';
import '../../state/drawings_controller.dart';
import '../sketchbook/drawing_detail_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';
import 'comparison_screen.dart';

/// Drawings from the same day of earlier months and years.
class OnThisDayScreen extends StatefulWidget {
  const OnThisDayScreen({super.key});

  @override
  State<OnThisDayScreen> createState() => _OnThisDayScreenState();
}

class _OnThisDayScreenState extends State<OnThisDayScreen> {
  Future<List<OnThisDayItem>>? _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<MemoriesRepository>().onThisDay(todayKey());
  }

  Future<void> _compare(Drawing old) async {
    final MemoriesRepository repo = context.read<MemoriesRepository>();
    final DrawingsController drawings = context.read<DrawingsController>();
    final Drawing? latest = await repo.latestDrawing();
    final Drawing? full = await drawings.repository.getById(old.id);
    final Drawing? latestFull =
        latest == null ? null : await drawings.repository.getById(latest.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            ComparisonScreen(initialA: full, initialB: latestFull),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.memOnThisDay)),
      body: FutureBuilder<List<OnThisDayItem>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<OnThisDayItem>> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final List<OnThisDayItem> items = snap.data ?? const <OnThisDayItem>[];
          if (items.isEmpty) {
            return const ComingSoonView(
              icon: Icons.history,
              title: AppStrings.memOnThisDay,
              message: AppStrings.onThisDayEmpty,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.m),
            itemCount: items.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: AppSpacing.m),
            itemBuilder: (BuildContext context, int index) {
              final OnThisDayItem item = items[index];
              final Drawing d = item.drawing;
              return AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.agoLabel(item.monthsBack),
                      style: textTheme.titleMedium,
                    ),
                    Text(
                      formatDateKey(d.activityDate),
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        height: 220,
                        width: double.infinity,
                        child: DrawingImage(
                          relativePath: d.imagePath,
                          fit: BoxFit.cover,
                          cacheWidth: 900,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    Text(
                      d.title.isEmpty ? AppStrings.untitled : d.title,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.s),
                    Wrap(
                      spacing: AppSpacing.s,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (BuildContext context) =>
                                  DrawingDetailScreen(drawingId: d.id),
                            ),
                          ),
                          child: const Text(AppStrings.onThisDayOpen),
                        ),
                        OutlinedButton(
                          onPressed: () => _compare(d),
                          child: const Text(AppStrings.onThisDayCompare),
                        ),
                      ],
                    ),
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
