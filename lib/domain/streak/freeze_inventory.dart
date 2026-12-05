/// One change to the freeze stock: earning (grant) or using one.
class FreezeEvent {
  const FreezeEvent({required this.timestamp, required this.isGrant});

  /// ISO time text, used to put events in order.
  final String timestamp;
  final bool isGrant;
}

/// How many freezes are available right now.
///
/// Start with [initial] (never more than [maxStored]). Then, in time order:
/// earning adds one (but never above the limit); using takes one away.
///
/// The limit is [maxStored]. After [bonusUnlockedAt] it is [bonusMaxStored]
/// instead (a reward). The bigger limit only matters for events from that
/// moment on, so unlocking it never hands out freezes by itself.
/// Pure and deterministic.
int computeFreezeStock({
  required int initial,
  required int maxStored,
  required List<FreezeEvent> events,
  int? bonusMaxStored,
  String? bonusUnlockedAt,
}) {
  final int baseCap = maxStored < 0 ? 0 : maxStored;
  int stock = initial < 0 ? 0 : initial;
  if (stock > baseCap) stock = baseCap;

  final List<FreezeEvent> sorted = List<FreezeEvent>.of(events)
    ..sort((FreezeEvent a, FreezeEvent b) {
      final int byTime = a.timestamp.compareTo(b.timestamp);
      if (byTime != 0) return byTime;
      if (a.isGrant == b.isGrant) return 0;
      return a.isGrant ? -1 : 1;
    });

  for (final FreezeEvent event in sorted) {
    if (event.isGrant) {
      int cap = baseCap;
      if (bonusMaxStored != null &&
          bonusUnlockedAt != null &&
          event.timestamp.compareTo(bonusUnlockedAt) >= 0) {
        cap = bonusMaxStored < 0 ? 0 : bonusMaxStored;
      }
      if (stock < cap) stock += 1;
    } else if (stock > 0) {
      stock -= 1;
    }
  }
  return stock;
}

/// Why a Streak Freeze could not be used.
enum FreezeError {
  invalidDate,
  tooOld,
  tooEarly,
  alreadyDrawn,
  alreadyFrozen,
  restDay,
  nothingToProtect,
  noFreezes,
}

class FreezeException implements Exception {
  const FreezeException(this.error, {this.windowDays = 0});

  final FreezeError error;

  /// Filled for [FreezeError.tooOld], so the message can mention it.
  final int windowDays;

  @override
  String toString() => 'FreezeException($error)';
}
