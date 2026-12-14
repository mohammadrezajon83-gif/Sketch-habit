import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/services/widget_sync.dart';

void main() {
  test('the widget shows the streak and today\'s status', () {
    final WidgetTexts a = widgetTexts(streak: 12, drawnToday: true);
    expect(a.streak, contains('12 days'));
    expect(a.status, contains('Drawn today'));
    expect(a.action, contains('Add drawing'));

    final WidgetTexts b = widgetTexts(streak: 0, drawnToday: false);
    expect(b.streak, contains('0 days'));
    expect(b.status, 'Not drawn yet today');
  });

  test('one day is written in the singular', () {
    expect(widgetTexts(streak: 1, drawnToday: false).streak, contains('1 day'));
    expect(widgetTexts(streak: 1, drawnToday: false).streak, isNot(contains('days')));
  });
}
