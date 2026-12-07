import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../domain/mood/mood.dart';
import '../../state/mood_controller.dart';

/// Pick a mood and an energy level. Tap a chosen one again to clear it.
/// Everything is optional and private.
class MoodPicker extends StatelessWidget {
  const MoodPicker({
    super.key,
    required this.mood,
    required this.energy,
    required this.onMoodChanged,
    required this.onEnergyChanged,
    this.title = AppStrings.moodHowFelt,
  });

  final String? mood;
  final int? energy;
  final ValueChanged<String?> onMoodChanged;
  final ValueChanged<int?> onEnergyChanged;
  final String title;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.xs,
            children: [
              for (final String id in moodIds)
                ChoiceChip(
                  label: Text(AppStrings.moodLabel(id)),
                  selected: mood == id,
                  onSelected: (bool selected) => onMoodChanged(selected ? id : null),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Text(AppStrings.moodEnergy, style: textTheme.titleSmall),
          Text(
            AppStrings.moodEnergyHelp,
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.s,
            children: [
              for (int level = 1; level <= 5; level++)
                ChoiceChip(
                  label: Text('$level'),
                  selected: energy == level,
                  onSelected: (bool selected) =>
                      onEnergyChanged(selected ? level : null),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            AppStrings.moodNote,
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// A sheet for logging how you feel right now (not tied to a session).
Future<void> showMoodSheet(BuildContext context) async {
  final MoodController controller = context.read<MoodController>();
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  String? mood;
  int? energy;

  final bool? saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext sheetContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) {
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.m,
                0,
                AppSpacing.m,
                AppSpacing.m + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MoodPicker(
                      title: AppStrings.moodSheetTitle,
                      mood: mood,
                      energy: energy,
                      onMoodChanged: (String? v) => setSheetState(() => mood = v),
                      onEnergyChanged: (int? v) => setSheetState(() => energy = v),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.of(sheetContext).pop(true),
                        child: const Text(AppStrings.moodSave),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  if (saved == true && (mood != null || energy != null)) {
    try {
      await controller.add(mood: mood, energy: energy);
      messenger.showSnackBar(const SnackBar(content: Text(AppStrings.moodSaved)));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.saveError(e.toString()))),
      );
    }
  }
}
