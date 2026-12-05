import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/strings/freeze_error_text.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/streak/freeze_inventory.dart';
import '../../state/streak_controller.dart';

/// Asks the user to confirm, then uses ONE Streak Freeze for [date].
/// A freeze is never used without this confirmation.
Future<bool> confirmAndUseFreeze(BuildContext context, String date) async {
  final StreakController controller = context.read<StreakController>();
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final int available = controller.freezeStatus?.available ?? 0;
  final String shownDate = formatDateKey(date);

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text(AppStrings.freezeConfirmTitle),
        content: Text(
          AppStrings.freezeConfirmMessage(
            shownDate,
            available > 0 ? available - 1 : 0,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(AppStrings.freezeConfirmAction),
          ),
        ],
      );
    },
  );
  if (confirmed != true) return false;

  try {
    await controller.useFreeze(date);
    messenger.showSnackBar(
      SnackBar(content: Text(AppStrings.freezeUsed(shownDate))),
    );
    return true;
  } on FreezeException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(describeFreezeError(e))));
    return false;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(AppStrings.saveError(e.toString()))),
    );
    return false;
  }
}
