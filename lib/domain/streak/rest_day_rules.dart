import '../../core/utils/date_utils.dart';
import '../stats/stats_helpers.dart';

enum RestDayError { invalidDate, notThisWeek, alreadyChosen, pastDay }

class RestDayException implements Exception {
  const RestDayException(this.error);

  final RestDayError error;

  @override
  String toString() => 'RestDayException($error)';
}

/// Rules for choosing the weekly rest day (weeks run Monday to Sunday):
/// - exactly one rest day per week
/// - it must be in the CURRENT week, and today or later
/// - once chosen it cannot be changed until the next week starts
///
/// Returns the problem, or null when the choice is allowed.
RestDayError? checkRestDayChoice({
  required String date,
  required String today,
  required bool weekAlreadyHasRestDay,
}) {
  if (!isValidDateKey(date) || !isValidDateKey(today)) {
    return RestDayError.invalidDate;
  }
  if (weekStartKey(date) != weekStartKey(today)) {
    return RestDayError.notThisWeek;
  }
  if (weekAlreadyHasRestDay) return RestDayError.alreadyChosen;
  if (date.compareTo(today) < 0) return RestDayError.pastDay;
  return null;
}
