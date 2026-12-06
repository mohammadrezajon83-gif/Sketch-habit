import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../domain/prompts/prompt.dart';
import '../../state/prompts_controller.dart';
import 'prompt_detail_view.dart';
import 'prompt_edit_screen.dart';

class PromptDetailScreen extends StatelessWidget {
  const PromptDetailScreen({super.key, required this.promptId});

  final String promptId;

  Future<void> _edit(BuildContext context) async {
    final PromptsController controller = context.read<PromptsController>();
    final Prompt? prompt = await controller.repository.getById(promptId);
    if (prompt == null || !context.mounted) return;
    final Object? result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (BuildContext context) => PromptEditScreen(existing: prompt),
      ),
    );
    if (result == 'deleted' && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isCustom = promptId.startsWith('custom_');

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.promptsTitle),
        actions: [
          if (isCustom)
            IconButton(
              tooltip: AppStrings.promptEdit,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(context),
            ),
        ],
      ),
      body: PromptDetailView(promptId: promptId),
    );
  }
}
