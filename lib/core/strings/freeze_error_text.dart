import '../../domain/streak/freeze_inventory.dart';
import 'app_strings.dart';

/// Turns a FreezeException into a message the user can read.
String describeFreezeError(FreezeException exception) {
  switch (exception.error) {
    case FreezeError.invalidDate:
      return AppStrings.freezeErrInvalid;
    case FreezeError.tooOld:
      return AppStrings.freezeErrTooOld(exception.windowDays);
    case FreezeError.tooEarly:
      return AppStrings.freezeErrTooEarly;
    case FreezeError.alreadyDrawn:
      return AppStrings.freezeErrAlreadyDrawn;
    case FreezeError.alreadyFrozen:
      return AppStrings.freezeErrAlreadyFrozen;
    case FreezeError.restDay:
      return AppStrings.freezeErrRestDay;
    case FreezeError.nothingToProtect:
      return AppStrings.freezeErrNothingToProtect;
    case FreezeError.noFreezes:
      return AppStrings.freezeErrNoFreezes;
  }
}
