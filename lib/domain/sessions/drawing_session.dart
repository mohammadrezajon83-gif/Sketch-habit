enum SessionStatus { running, paused, finished }

SessionStatus sessionStatusFromText(String value) {
  switch (value) {
    case 'paused':
      return SessionStatus.paused;
    case 'finished':
      return SessionStatus.finished;
    default:
      return SessionStatus.running;
  }
}

/// Goal presets of the timer, in minutes.
const List<int> timerPresetMinutes = <int>[5, 15, 30, 60];

/// One drawing session (the timer).
///
/// The timer never counts with a running counter. It stores WHEN it started
/// and how long it was paused, and calculates the elapsed time from those
/// times. So it stays correct when the app is in the background, the screen
/// is locked, or the phone restarts.
class DrawingSession {
  const DrawingSession({
    required this.id,
    required this.activityDate,
    required this.startedAt,
    required this.status,
    this.endedAt,
    this.pausedAt,
    this.pausedTotalSeconds = 0,
    this.durationSeconds = 0,
    this.goalSeconds,
    this.notes = '',
  });

  final String id;

  /// The local calendar date the session started on, "YYYY-MM-DD".
  final String activityDate;
  final DateTime startedAt;
  final SessionStatus status;
  final DateTime? endedAt;
  final DateTime? pausedAt;

  /// Seconds spent in earlier pauses.
  final int pausedTotalSeconds;

  /// The saved length, filled when the session is finished.
  final int durationSeconds;
  final int? goalSeconds;
  final String notes;

  bool get isActive => status != SessionStatus.finished;

  /// Seconds of real drawing time at moment [now].
  int elapsedSecondsAt(DateTime now) {
    if (status == SessionStatus.finished) return durationSeconds;
    final DateTime end = status == SessionStatus.paused ? (pausedAt ?? now) : now;
    final int total = end.difference(startedAt).inSeconds - pausedTotalSeconds;
    return total < 0 ? 0 : total;
  }

  factory DrawingSession.fromRow(Map<String, Object?> row) {
    DateTime? parse(Object? value) =>
        value == null ? null : DateTime.parse(value as String);
    return DrawingSession(
      id: row['id'] as String,
      activityDate: row['activity_date'] as String,
      startedAt: DateTime.parse(row['started_at'] as String),
      status: sessionStatusFromText(row['status'] as String),
      endedAt: parse(row['ended_at']),
      pausedAt: parse(row['paused_at']),
      pausedTotalSeconds: (row['paused_total_seconds'] as int?) ?? 0,
      durationSeconds: (row['duration_seconds'] as int?) ?? 0,
      goalSeconds: row['goal_seconds'] as int?,
      notes: (row['notes'] as String?) ?? '',
    );
  }
}

/// 75 -> "01:15", 3725 -> "1:02:05"
String formatClock(int totalSeconds) {
  final int seconds = totalSeconds < 0 ? 0 : totalSeconds;
  final int h = seconds ~/ 3600;
  final int m = (seconds % 3600) ~/ 60;
  final int s = seconds % 60;
  final String mm = m.toString().padLeft(2, '0');
  final String ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}
