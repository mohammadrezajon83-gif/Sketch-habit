import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/core/strings/app_strings.dart';
import 'package:sketch_habit/domain/memories/memory_models.dart';

void main() {
  test('same day, some months back', () {
    expect(sameDayMonthsBack('2026-12-05', 1), '2026-11-05');
    expect(sameDayMonthsBack('2026-12-05', 6), '2026-06-05');
    expect(sameDayMonthsBack('2026-12-05', 12), '2025-12-05');
    expect(sameDayMonthsBack('2026-12-05', 36), '2023-12-05');
    expect(sameDayMonthsBack('2026-01-15', 1), '2025-12-15');
  });

  test('the day is cut to the length of the month', () {
    expect(sameDayMonthsBack('2026-03-31', 1), '2026-02-28');
    expect(sameDayMonthsBack('2028-03-31', 1), '2028-02-29');
    expect(sameDayMonthsBack('2026-05-31', 1), '2026-04-30');
  });

  test('month helpers', () {
    expect(monthLabelOf('2026-12'), 'December 2026');
    expect(firstDayOfMonth('2026-12'), '2026-12-01');
    expect(lastDayOfMonth('2026-12'), '2026-12-31');
    expect(lastDayOfMonth('2028-02'), '2028-02-29');
    expect(lastDayOfMonth('2026-02'), '2026-02-28');
  });

  test('time labels', () {
    expect(AppStrings.agoLabel(1), '1 month ago');
    expect(AppStrings.agoLabel(6), '6 months ago');
    expect(AppStrings.agoLabel(12), '1 year ago');
    expect(AppStrings.agoLabel(18), '1 year and 6 months ago');
    expect(AppStrings.agoLabel(36), '3 years ago');
    expect(AppStrings.apartLabel(1), '1 day apart');
    expect(AppStrings.apartLabel(10), '10 days apart');
    expect(AppStrings.apartLabel(90), '3 months apart');
  });
}
