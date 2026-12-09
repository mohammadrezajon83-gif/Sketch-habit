import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/memories_repository.dart';
import '../../domain/drawing_options.dart';
import '../../domain/memories/memory_models.dart';
import '../../domain/models/drawing.dart';
import '../../state/drawings_controller.dart';
import '../common/drawing_picker_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';

/// Two drawings side by side, with their dates, titles, categories and notes.
class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({super.key, this.initialA, this.initialB});

  final Drawing? initialA;
  final Drawing? initialB;

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  Drawing? _a;
  Drawing? _b;
  String? _category;

  @override
  void initState() {
    super.initState();
    _a = widget.initialA;
    _b = widget.initialB;
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pick(bool first) async {
    final MemoriesRepository repo = context.read<MemoriesRepository>();
    final DrawingsController drawings = context.read<DrawingsController>();
    final List<String>? ids = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute<List<String>>(
        builder: (BuildContext context) => DrawingPickerScreen(
          title: AppStrings.compareChoose,
          initialSelected: const <String>{},
          single: true,
          loader: () => repo.newestDrawings(),
        ),
      ),
    );
    if (ids == null || ids.isEmpty) return;
    final Drawing? picked = await drawings.repository.getById(ids.first);
    if (picked == null || !mounted) return;
    setState(() {
      if (first) {
        _a = picked;
      } else {
        _b = picked;
      }
    });
  }

  Future<void> _firstLatest() async {
    final MemoriesRepository repo = context.read<MemoriesRepository>();
    final DrawingsController drawings = context.read<DrawingsController>();
    try {
      final DrawingPair pair = await repo.firstAndLatest(category: _category);
      if (pair.first == null || pair.latest == null) {
        if (mounted) _toast(AppStrings.compareNoPair);
        return;
      }
      final Drawing? a = await drawings.repository.getById(pair.first!.id);
      final Drawing? b = await drawings.repository.getById(pair.latest!.id);
      if (!mounted) return;
      setState(() {
        _a = a;
        _b = b;
      });
    } catch (e) {
      if (mounted) _toast(AppStrings.saveError(e.toString()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Drawing? a = _a;
    final Drawing? b = _b;

    String? apart;
    if (a != null && b != null) {
      final int days = daysBetweenKeys(a.activityDate, b.activityDate).abs();
      apart = AppStrings.apartLabel(days);
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.memCompare)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String?>(
                  value: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: AppStrings.filterCategory,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text(AppStrings.compareAnyCategory),
                    ),
                    for (final String id in drawingCategoryIds)
                      DropdownMenuItem<String?>(
                        value: id,
                        child: Text(AppStrings.categoryLabel(id)),
                      ),
                  ],
                  onChanged: (String? v) => setState(() => _category = v),
                ),
                const SizedBox(height: AppSpacing.s),
                Wrap(
                  spacing: AppSpacing.s,
                  runSpacing: AppSpacing.xs,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _firstLatest,
                      icon: const Icon(Icons.compare),
                      label: const Text(AppStrings.compareFirstLatest),
                    ),
                    if (a != null || b != null)
                      OutlinedButton.icon(
                        onPressed: () => setState(() {
                          final Drawing? t = _a;
                          _a = _b;
                          _b = t;
                        }),
                        icon: const Icon(Icons.swap_horiz),
                        label: const Text(AppStrings.compareSwap),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Side(
                  label: AppStrings.compareBefore,
                  drawing: a,
                  onPick: () => _pick(true),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: _Side(
                  label: AppStrings.compareAfter,
                  drawing: b,
                  onPick: () => _pick(false),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Text(
            apart ?? AppStrings.compareNeedTwo,
            textAlign: TextAlign.center,
            style: textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.label, required this.drawing, required this.onPick});

  final String label;
  final Drawing? drawing;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Drawing? d = drawing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        AspectRatio(
          aspectRatio: 3 / 4,
          child: GestureDetector(
            onTap: onPick,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              alignment: Alignment.center,
              child: d == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined,
                            size: 40, color: scheme.onSurfaceVariant),
                        const SizedBox(height: AppSpacing.xs),
                        Text(AppStrings.compareChoose,
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall),
                      ],
                    )
                  : DrawingImage(
                      relativePath: d.imagePath,
                      fit: BoxFit.contain,
                      cacheWidth: 900,
                      semanticLabel:
                          d.title.isEmpty ? AppStrings.untitled : d.title,
                    ),
            ),
          ),
        ),
        if (d != null) ...[
          const SizedBox(height: AppSpacing.s),
          Text(
            d.title.isEmpty ? AppStrings.untitled : d.title,
            style: textTheme.titleSmall,
          ),
          Text(
            formatDateKey(d.activityDate),
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (d.category != null)
            Text(AppStrings.categoryLabel(d.category!), style: textTheme.bodySmall),
          if (d.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(d.notes, style: textTheme.bodySmall),
            ),
          TextButton(
            onPressed: onPick,
            child: const Text(AppStrings.compareChange),
          ),
        ],
      ],
    );
  }
}
