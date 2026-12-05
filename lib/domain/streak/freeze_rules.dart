/// The Streak Freeze rules. They are fixed, not settings the user can change.
/// To change a rule later, change it here (and only here).
class FreezeRules {
  FreezeRules._();

  /// Freezes you own when you start.
  static const int startingFreezes = 3;

  /// How many freezes you can keep at most.
  static const int baseMaxFreezes = 3;

  /// The bigger limit you get as a reward.
  static const int bonusMaxFreezes = 5;

  /// Reach a streak this long and the bigger limit unlocks (for good).
  static const int bonusUnlockStreakDays = 30;

  /// Every time your streak grows by this many days, you earn one freeze.
  static const int earnEveryStreakDays = 7;

  /// A missed day can still be protected for this many days afterwards.
  static const int recoveryWindowDays = 2;
}
