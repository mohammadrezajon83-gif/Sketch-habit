import '../../domain/streak/rest_day_rules.dart';
import 'app_strings.dart';

/// Turns a RestDayException into a message the user can read.
String describeRestError(RestDayException exception) {
  switch (exception.error) {
    case RestDayError.invalidDate:
      return AppStrings.restErrInvalid;
    case RestDayError.notThisWeek:
      return AppStrings.restErrNotThisWeek;
    case RestDayError.alreadyChosen:
      return AppStrings.restErrAlreadyChosen;
    case RestDayError.pastDay:
      return AppStrings.restErrPast;
  }
}
