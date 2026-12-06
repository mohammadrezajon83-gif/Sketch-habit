import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../domain/models/drawing.dart';
import '../../domain/prompts/prompt.dart';
import '../../state/drawings_controller.dart';
import '../../state/prompts_controller.dart';
import '../common/drawing_picker_screen.dart';
import '../sketchbook/add_edit_drawing_screen.dart';
import '../sketchbook/drawing_detail_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';

class _PromptBundle {
  const _PromptBundle(this.prompt, this.drawings);

  final Prompt? prompt;
  final List<Drawing> drawings;
}

/// One prompt with all its actions. Used for "Today" and for the detail page.
class PromptDetailView extends StatefulWidget {
  const PromptDetailView({super.key, required this.promptId});

  final String promptId;

  @override
  State<PromptDetailView> createState() => _PromptDetailViewState();
}

class _PromptDetailViewState extends State<PromptDetailView> {
  Future<_PromptBundle>? _future;
  int _revision = -1;
  String? _loadedId;

  Future<_PromptBundle> _load(PromptsController controller) async {
    final Prompt? prompt = await controller.repository.getById(widget.promptId);
    final List<Drawing> drawings =
        await controller.repository.getAttachedDrawings(widget.promptId);
    return _PromptBundle(prompt, drawings);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) _toast(AppStrings.saveError(e.toString()));
    }
  }

  Future<void> _drawIt(Prompt prompt) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) =>
            AddEditDrawingScreen(promptId: prompt.id),
      ),
    );
    if (mounted) {
      // Drawings changed: load this screen again.
      context.read<PromptsController>().refreshToday();
    }
  }

  Future<void> _attach(Prompt prompt, List<Drawing> current) async {
    final PromptsController controller = context.read<PromptsController>();
    final List<String>? chosen = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute<List<String>>(
        builder: (BuildContext context) => DrawingPickerScreen(
          title: AppStrings.pickerAttachTitle,
          initialSelected: current.map((Drawing d) => d.id).toSet(),
        ),
      ),
    );
    if (chosen == null) return;
    await _guard(() => controller.attachDrawings(prompt.id, chosen));
  }

  @override
  Widget build(BuildContext context) {
    final PromptsController controller = context.watch<PromptsController>();
    context.watch<DrawingsController>();

    if (_future == null ||
        _revision != controller.revision ||
        _loadedId != widget.promptId) {
      _revision = controller.revision;
      _loadedId = widget.promptId;
      _future = _load(controller);
    }

    return FutureBuilder<_PromptBundle>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<_PromptBundle> snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final Prompt? prompt = snapshot.data?.prompt;
        if (snapshot.hasError || prompt == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.l),
              child: Text(
                snapshot.hasError ? '${snapshot.error}' : AppStrings.promptsNone,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return _buildContent(controller, prompt, snapshot.data!.drawings);
      },
    );
  }

  Widget _buildContent(
    PromptsController controller,
    Prompt prompt,
    List<Drawing> drawings,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isToday = controller.today?.id == prompt.id;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.xs,
          children: [
            Chip(label: Text(AppStrings.categoryLabel(prompt.category))),
            Chip(label: Text(AppStrings.promptStatusLabel(prompt.status))),
            if (prompt.isCustom)
              const Chip(label: Text(AppStrings.promptCustomBadge)),
          ],
        ),
        const SizedBox(height: AppSpacing.m),
        AppCard(
          child: Text(
            prompt.text,
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (prompt.notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          Text(prompt.notes, style: textTheme.bodyMedium),
        ],
        if (prompt.completedAt != null) ...[
          const SizedBox(height: AppSpacing.s),
          Text(
            formatDateKey(prompt.completedAt!.substring(0, 10)),
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: AppSpacing.l),
        FilledButton.icon(
          onPressed: () => _drawIt(prompt),
          icon: const Icon(Icons.brush),
          label: const Text(AppStrings.promptDrawIt),
        ),
        const SizedBox(height: AppSpacing.s),
        FilledButton.tonalIcon(
          onPressed: () => _attach(prompt, drawings),
          icon: const Icon(Icons.attach_file),
          label: const Text(AppStrings.promptAttach),
        ),
        const SizedBox(height: AppSpacing.s),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.xs,
          children: [
            if (!prompt.isCompleted)
              OutlinedButton.icon(
                onPressed: () => _guard(
                  () => controller.setSaved(prompt.id, !prompt.isSaved),
                ),
                icon: Icon(
                  prompt.isSaved ? Icons.bookmark_remove : Icons.bookmark_add_outlined,
                ),
                label: Text(
                  prompt.isSaved ? AppStrings.promptUnsave : AppStrings.promptSave,
                ),
              ),
            if (isToday && !prompt.isCompleted)
              OutlinedButton.icon(
                onPressed: () => _guard(controller.skipToday),
                icon: const Icon(Icons.skip_next),
                label: const Text(AppStrings.promptSkip),
              ),
            OutlinedButton.icon(
              onPressed: () => _guard(
                () => controller.setCompleted(prompt.id, !prompt.isCompleted),
              ),
              icon: Icon(
                prompt.isCompleted ? Icons.undo : Icons.check_circle_outline,
              ),
              label: Text(
                prompt.isCompleted
                    ? AppStrings.promptUncomplete
                    : AppStrings.promptComplete,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.l),
        Text(AppStrings.promptAttachedTitle, style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.s),
        if (drawings.isEmpty)
          Text(AppStrings.promptNoAttached, style: textTheme.bodyMedium)
        else
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: drawings.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(width: AppSpacing.s),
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
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}
