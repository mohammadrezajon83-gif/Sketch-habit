import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/main.dart';

void main() {
  testWidgets('Build test screen shows and counts taps', (tester) async {
    await tester.pumpWidget(const SketchHabitApp());

    expect(find.text('Build works!'), findsOneWidget);
    expect(find.text('Taps: 0'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(find.text('Taps: 1'), findsOneWidget);
  });
}
