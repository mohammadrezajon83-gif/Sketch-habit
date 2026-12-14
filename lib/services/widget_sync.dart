import 'package:home_widget/home_widget.dart';

import '../core/strings/app_strings.dart';

/// The three lines the home screen widget shows.
class WidgetTexts {
  const WidgetTexts(this.streak, this.status, this.action);

  final String streak;
  final String status;
  final String action;
}

WidgetTexts widgetTexts({required int streak, required bool drawnToday}) {
  return WidgetTexts(
    AppStrings.widgetStreak(streak),
    drawnToday ? AppStrings.widgetDrawn : AppStrings.widgetNotYet,
    AppStrings.widgetAdd,
  );
}

/// Sends the streak to the home screen widget. If anything goes wrong
/// (for example no widget is on the home screen) nothing happens.
class WidgetSync {
  String? _last;

  Future<void> push({required int streak, required bool drawnToday}) async {
    final WidgetTexts t = widgetTexts(streak: streak, drawnToday: drawnToday);
    final String key = '${t.streak}|${t.status}';
    if (key == _last) return;
    try {
      await HomeWidget.saveWidgetData<String>('streak_text', t.streak);
      await HomeWidget.saveWidgetData<String>('status_text', t.status);
      await HomeWidget.saveWidgetData<String>('action_text', t.action);
      await HomeWidget.updateWidget(androidName: 'StreakWidgetProvider');
      _last = key;
    } catch (_) {}
  }
}
