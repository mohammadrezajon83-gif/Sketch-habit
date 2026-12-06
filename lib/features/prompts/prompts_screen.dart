import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../domain/drawing_options.dart';
import '../../domain/prompts/prompt.dart';
import '../../state/prompts_controller.dart';
import 'prompt_detail_screen.dart';
import 'prompt_detail_view.dart';
import 'prompt_edit_screen.dart';

/// Today's prompt, saved prompts, and the whole collection.
class PromptsScreen extends StatelessWidget {
  const PromptsScreen({super.key});

  void _openDetail(BuildContext context, Prompt prompt) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            PromptDetailScreen(promptId: prompt.id),
      ),
    );
  }

  void _create(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<Object>(
        builder: (BuildContext context) => const PromptEditScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PromptsController controller = context.watch<PromptsController>();
    final Prompt? today = controller.today;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(AppStrings.promptsTitle),
          actions: [
            IconButton(
              tooltip: AppStrings.promptNew,
              icon: const Icon(Icons.add),
              onPressed: () => _create(context),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: AppStrings.promptsTabToday),
              Tab(text: AppStrings.promptsTabSaved),
              Tab(text: AppStrings.promptsTabAll),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            today == null
                ? const ComingSoonView(
                    icon: Icons.lightbulb_outline,
                    title: AppStrings.promptsNone,
                    message: '',
                  )
                : PromptDetailView(promptId: today.id),
            _PromptList(
              loader: (PromptsController c) => c.repository.getSaved(),
              emptyText: AppStrings.promptsSavedEmpty,
              onTap: (Prompt p) => _openDetail(context, p),
            ),
            _AllPrompts(onTap: (Prompt p) => _openDetail(context, p)),
          ],
        ),
      ),
    );
  }
}

class _PromptList extends StatefulWidget {
  const _PromptList({
    required this.loader,
    required this.emptyText,
    required this.onTap,
  });

  final Future<List<Prompt>> Function(PromptsController) loader;
  final String emptyText;
  final ValueChanged<Prompt> onTap;

  @override
  State<_PromptList> createState() => _PromptListState();
}

class _PromptListState extends State<_PromptList> {
  Future<List<Prompt>>? _future;
  int _revision = -1;

  @override
  Widget build(BuildContext context) {
    final PromptsController controller = context.watch<PromptsController>();
    if (_future == null || _revision != controller.revision) {
      _revision = controller.revision;
      _future = widget.loader(controller);
    }
    return FutureBuilder<List<Prompt>>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<List<Prompt>> snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final List<Prompt> prompts = snapshot.data ?? const <Prompt>[];
        if (snapshot.hasError) {
          return Center(child: Text('${snapshot.error}'));
        }
        if (prompts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.l),
              child: Text(widget.emptyText, textAlign: TextAlign.center),
            ),
          );
        }
        return _PromptTiles(prompts: prompts, onTap: widget.onTap);
      },
    );
  }
}

class _AllPrompts extends StatefulWidget {
  const _AllPrompts({required this.onTap});

  final ValueChanged<Prompt> onTap;

  @override
  State<_AllPrompts> createState() => _AllPromptsState();
}

class _AllPromptsState extends State<_AllPrompts> {
  String? _category;
  String? _status;
  Future<List<Prompt>>? _future;
  int _revision = -1;
  String? _loadedCategory;
  String? _loadedStatus;

  @override
  Widget build(BuildContext context) {
    final PromptsController controller = context.watch<PromptsController>();
    if (_future == null ||
        _revision != controller.revision ||
        _loadedCategory != _category ||
        _loadedStatus != _status) {
      _revision = controller.revision;
      _loadedCategory = _category;
      _loadedStatus = _status;
      _future = controller.repository.getAll(category: _category, status: _status);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.m,
            AppSpacing.s,
            AppSpacing.m,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  value: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: AppStrings.promptFilterCategory,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text(AppStrings.promptFilterAny),
                    ),
                    for (final String id in drawingCategoryIds)
                      DropdownMenuItem<String?>(
                        value: id,
                        child: Text(
                          AppStrings.categoryLabel(id),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (String? value) => setState(() => _category = value),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  value: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: AppStrings.promptFilterStatus,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text(AppStrings.promptFilterAny),
                    ),
                    for (final String status in PromptStatus.all)
                      DropdownMenuItem<String?>(
                        value: status,
                        child: Text(AppStrings.promptStatusLabel(status)),
                      ),
                  ],
                  onChanged: (String? value) => setState(() => _status = value),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Prompt>>(
            future: _future,
            builder:
                (BuildContext context, AsyncSnapshot<List<Prompt>> snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('${snapshot.error}'));
              }
              final List<Prompt> prompts = snapshot.data ?? const <Prompt>[];
              if (prompts.isEmpty) {
                return const Center(child: Text(AppStrings.promptsAllEmpty));
              }
              return _PromptTiles(prompts: prompts, onTap: widget.onTap);
            },
          ),
        ),
      ],
    );
  }
}

class _PromptTiles extends StatelessWidget {
  const _PromptTiles({required this.prompts, required this.onTap});

  final List<Prompt> prompts;
  final ValueChanged<Prompt> onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.m),
      itemCount: prompts.length,
      itemBuilder: (BuildContext context, int index) {
        final Prompt prompt = prompts[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s),
          child: AppCard(
            onTap: () => onTap(prompt),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prompt.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${AppStrings.categoryLabel(prompt.category)} · '
                        '${AppStrings.promptStatusLabel(prompt.status)}'
                        '${prompt.isCustom ? ' · ${AppStrings.promptCustomBadge}' : ''}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                if (prompt.isCompleted)
                  Icon(Icons.check_circle, color: scheme.primary)
                else if (prompt.isSaved)
                  Icon(Icons.bookmark, color: scheme.primary),
              ],
            ),
          ),
        );
      },
    );
  }
}
