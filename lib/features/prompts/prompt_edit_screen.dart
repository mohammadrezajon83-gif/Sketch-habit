import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/drawing_options.dart';
import '../../domain/prompts/prompt.dart';
import '../../state/prompts_controller.dart';

/// Create or edit one of the user's own prompts.
class PromptEditScreen extends StatefulWidget {
  const PromptEditScreen({super.key, this.existing});

  final Prompt? existing;

  @override
  State<PromptEditScreen> createState() => _PromptEditScreenState();
}

class _PromptEditScreenState extends State<PromptEditScreen> {
  late final TextEditingController _text;
  late final TextEditingController _notes;
  String? _category;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.existing?.text ?? '');
    _notes = TextEditingController(text: widget.existing?.notes ?? '');
    _category = widget.existing?.category;
  }

  @override
  void dispose() {
    _text.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_text.text.trim().isEmpty) {
      _toast(AppStrings.promptTextRequired);
      return;
    }
    final String? category = _category;
    if (category == null) {
      _toast(AppStrings.promptCategoryRequired);
      return;
    }
    final PromptsController controller = context.read<PromptsController>();
    final NavigatorState navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      if (_isEdit) {
        await controller.updateCustom(
          widget.existing!.id,
          text: _text.text,
          category: category,
          notes: _notes.text,
        );
      } else {
        await controller.createCustom(
          text: _text.text,
          category: category,
          notes: _notes.text,
        );
      }
      navigator.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast(AppStrings.saveError(e.toString()));
    }
  }

  Future<void> _delete() async {
    final PromptsController controller = context.read<PromptsController>();
    final NavigatorState navigator = Navigator.of(context);
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text(AppStrings.promptDeleteTitle),
          content: const Text(AppStrings.promptDeleteMessage),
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
    if (yes != true) return;
    try {
      await controller.deleteCustom(widget.existing!.id);
      navigator.pop('deleted');
    } catch (e) {
      if (mounted) _toast(AppStrings.saveError(e.toString()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? AppStrings.promptEdit : AppStrings.promptNew),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: AppStrings.detailDelete,
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          TextField(
            controller: _text,
            textCapitalization: TextCapitalization.sentences,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: AppStrings.promptFieldText,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          DropdownButtonFormField<String>(
            value: _category,
            decoration: const InputDecoration(
              labelText: AppStrings.promptFieldCategory,
              border: OutlineInputBorder(),
            ),
            items: [
              for (final String id in drawingCategoryIds)
                DropdownMenuItem<String>(
                  value: id,
                  child: Text(AppStrings.categoryLabel(id)),
                ),
            ],
            onChanged: (String? value) => setState(() => _category = value),
          ),
          const SizedBox(height: AppSpacing.m),
          TextField(
            controller: _notes,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: AppStrings.promptFieldNotes,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? AppStrings.saving : AppStrings.save),
          ),
        ],
      ),
    );
  }
}
