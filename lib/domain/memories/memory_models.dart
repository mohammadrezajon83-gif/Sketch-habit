import '../../core/utils/date_utils.dart';
import '../../core/strings/app_strings.dart';
import '../models/drawing.dart';

/// "2026-12" -> "December 2026"
String monthLabelOf(String monthKey) {
  final int year = int.parse(monthKey.substring(0, 4));
  final int month = int.parse(monthKey.substring(5, 7));
  return '${AppStrings.monthsLong[month - 1]} $year';
}

String firstDayOfMonth(String monthKey) => '$monthKey-01';

String lastDayOfMonth(String monthKey) {
  final int year = int.parse(monthKey.substring(0, 4));
  final int month = int.parse(monthKey.substring(5, 7));
  return dateKeyFromDate(DateTime(year, month + 1, 0));
}

/// The same day of the month, [monthsBack] months earlier. The day is cut to
/// the length of that month (31 March minus 1 month is 28 February).
String sameDayMonthsBack(String today, int monthsBack) {
  final DateTime t = dateFromKey(today);
  final int total = t.year * 12 + (t.month - 1) - monthsBack;
  final int year = total ~/ 12;
  final int month = total % 12 + 1;
  final int lastDay = DateTime(year, month + 1, 0).day;
  final int day = t.day > lastDay ? lastDay : t.day;
  return dateKeyFromDate(DateTime(year, month, day));
}

class DrawingPair {
  const DrawingPair(this.first, this.latest);

  final Drawing? first;
  final Drawing? latest;
}

class OnThisDayItem {
  const OnThisDayItem(this.drawing, this.monthsBack);

  final Drawing drawing;
  final int monthsBack;
}

class MilestoneItem {
  const MilestoneItem(this.achievementId, this.unlockedAt);

  final String achievementId;
  final String unlockedAt;
}

class CategoryTotal {
  const CategoryTotal(this.category, this.count);

  final String category;
  final int count;
}

class MonthRecap {
  const MonthRecap({
    required this.monthKey,
    required this.totalDrawings,
    required this.activeDays,
    required this.hours,
    required this.longestStreak,
    required this.topCategories,
    required this.favorites,
    required this.milestones,
    required this.challengesCompleted,
    required this.highlights,
    required this.highlightsChosen,
    required this.finalizedAt,
  });

  final String monthKey;
  final int totalDrawings;
  final int activeDays;
  final double hours;

  /// The longest streak inside this month only.
  final int longestStreak;
  final List<CategoryTotal> topCategories;
  final List<Drawing> favorites;
  final List<MilestoneItem> milestones;
  final int challengesCompleted;

  /// The drawings for the collage (chosen by the user, or suggested).
  final List<Drawing> highlights;

  /// false while the highlights are only a suggestion.
  final bool highlightsChosen;
  final String? finalizedAt;

  bool get isFinal => finalizedAt != null;
}

class RecapSummary {
  const RecapSummary(this.monthKey, this.drawings, this.finalized);

  final String monthKey;
  final int drawings;
  final bool finalized;
}

class ArtEvent {
  const ArtEvent({
    required this.id,
    required this.date,
    required this.title,
    required this.notes,
  });

  final String id;
  final String date;
  final String title;
  final String notes;
}

class TimelineMonth {
  const TimelineMonth({
    required this.monthKey,
    required this.drawings,
    required this.activeDays,
    required this.milestones,
    required this.events,
  });

  final String monthKey;
  final List<Drawing> drawings;
  final int activeDays;
  final List<MilestoneItem> milestones;
  final List<ArtEvent> events;
}
