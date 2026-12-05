import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/models/drawing.dart';
import '../../state/drawings_controller.dart';
import 'add_edit_drawing_screen.dart';
import 'widgets/drawing_image.dart';

class DrawingDetailScreen extends StatefulWidget {
  const DrawingDetailScreen({super.key, required this.drawingId});

  final String drawingId;

  @override
  State<DrawingDetailScreen> createState() => _DrawingDetailScreenState();
}

class _DrawingDetailScreenState extends State<DrawingDetailScreen> {
  Future<Drawing?>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future =
        context.read<DrawingsController>().repository.getById(widget.drawingId);
  }

  Future<void> _toggleFavorite(Drawing drawing) async {
    try {
      await context
          .read<DrawingsController>()
          .updateDrawing(drawing.copyWith(isFavorite: !drawing.isFavorite));
      if (!mounted) return;
      setState(_load);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.saveError(e.toString()))),
      );
    }
  }

  Future<void> _edit(Drawing drawing) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) =>
            AddEditDrawingScreen(existing: drawing),
      ),
    );
    if (changed == true && mounted) {
      setState(_load);
    }
  }

  Future<void> _confirmDelete(Drawing drawing) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text(AppStrings.deleteTitle),
          content: const Text(AppStrings.deleteMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(AppStrings.deleteConfirm),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final DrawingsController controller = context.read<DrawingsController>();
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await controller.deleteDrawing(drawing.id);
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.deleted)),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.saveError(e.toString()))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Drawing?>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<Drawing?> snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final Drawing? drawing = snapshot.data;
        if (snapshot.hasError || drawing == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.l),
                child: Text(
                  snapshot.hasError
                      ? '${snapshot.error}'
                      : AppStrings.notFound,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        return _buildContent(context, drawing);
      },
    );
  }

  Widget _buildContent(BuildContext context, Drawing drawing) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double imageHeight = MediaQuery.of(context).size.height * 0.5;

    final String title =
        drawing.title.isEmpty ? AppStrings.untitled : drawing.title;

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: AppStrings.detailFavorite,
            icon: Icon(
              drawing.isFavorite ? Icons.favorite : Icons.favorite_border,
              color: drawing.isFavorite ? scheme.primary : null,
            ),
            onPressed: () => _toggleFavorite(drawing),
          ),
          IconButton(
            tooltip: AppStrings.detailEdit,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(drawing),
          ),
          IconButton(
            tooltip: AppStrings.detailDelete,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(drawing),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          0,
          AppSpacing.m,
          AppSpacing.xl,
        ),
        children: [
          Container(
            height: imageHeight,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: DrawingImage(
                relativePath: drawing.imagePath,
                fit: BoxFit.contain,
                cacheWidth: 2048,
                semanticLabel: title,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Text(title, style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.xs,
            children: [
              Chip(
                avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(formatDateKey(drawing.activityDate)),
              ),
              if (drawing.durationMinutes > 0)
                Chip(
                  avatar: const Icon(Icons.timer_outlined, size: 16),
                  label: Text(AppStrings.minutesLabel(drawing.durationMinutes)),
                ),
              if (drawing.category != null)
                Chip(label: Text(AppStrings.categoryLabel(drawing.category!))),
              if (drawing.isCompressed)
                const Chip(label: Text(AppStrings.compressedCopy)),
            ],
          ),
          if (drawing.notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.m),
            Text(AppStrings.labelNotes, style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(drawing.notes, style: textTheme.bodyMedium),
          ],
          if (drawing.tags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.m),
            Text(AppStrings.labelTags, style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.xs,
              children: [
                for (final String tag in drawing.tags) Chip(label: Text('#$tag')),
              ],
            ),
          ],
          if (drawing.skills.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.m),
            Text(AppStrings.labelSkills, style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.xs,
              children: [
                for (final String id in drawing.skills)
                  Chip(label: Text(AppStrings.skillLabel(id))),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
