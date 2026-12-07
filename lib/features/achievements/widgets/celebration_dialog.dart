import 'package:flutter/material.dart';

import '../../../core/strings/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../state/rewards_controller.dart';
import 'achievement_badge.dart';

/// A gentle pop-up for new achievements and finished challenges.
/// The badge grows in softly. With "reduce motion" on, there is no animation.
Future<void> showCelebrationDialog(
  BuildContext context,
  List<Celebration> items,
) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      final bool reduceMotion = MediaQuery.of(dialogContext).disableAnimations;
      final ColorScheme scheme = Theme.of(dialogContext).colorScheme;
      final TextTheme textTheme = Theme.of(dialogContext).textTheme;

      return AlertDialog(
        title: const Text(AppStrings.achNewTitle, textAlign: TextAlign.center),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final Celebration item in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.7, end: 1.0),
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 550),
                      curve: Curves.easeOutBack,
                      builder: (BuildContext context, double value, Widget? child) {
                        return Opacity(
                          opacity: value.clamp(0.0, 1.0).toDouble(),
                          child: Transform.scale(scale: value, child: child),
                        );
                      },
                      child: Semantics(
                        label: '${item.title}. ${item.subtitle}',
                        excludeSemantics: true,
                        child: Row(
                          children: [
                            if (item.achievement != null)
                              AchievementBadge(
                                def: item.achievement!,
                                unlocked: true,
                                size: 64,
                              )
                            else
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: scheme.primary,
                                ),
                                child: Icon(
                                  Icons.emoji_events,
                                  color: scheme.onPrimary,
                                  size: 30,
                                ),
                              ),
                            const SizedBox(width: AppSpacing.m),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.title, style: textTheme.titleMedium),
                                  Text(
                                    item.subtitle,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.achContinue),
          ),
        ],
      );
    },
  );
}
