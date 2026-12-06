import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/domain/sessions/drawing_session.dart';

DrawingSession make({
  required SessionStatus status,
  DateTime? pausedAt,
  int pausedTotal = 0,
  int duration = 0,
}) {
  return DrawingSession(
    id: 's',
    activityDate: '2026-12-05',
    startedAt: DateTime(2026, 12, 5, 10, 0, 0),
    status: status,
    pausedAt: pausedAt,
    pausedTotalSeconds: pausedTotal,
    durationSeconds: duration,
  );
}

void main() {
  test('a running session counts from the start time', () {
    final DrawingSession s = make(status: SessionStatus.running);
    expect(s.elapsedSecondsAt(DateTime(2026, 12, 5, 10, 10, 0)), 600);
    // The same start time gives the right answer hours later: no counter
    // is needed, so a locked screen cannot make it wrong.
    expect(s.elapsedSecondsAt(DateTime(2026, 12, 5, 12, 30, 0)), 9000);
  });

  test('earlier pauses are taken off', () {
    final DrawingSession s = make(status: SessionStatus.running, pausedTotal: 300);
    expect(s.elapsedSecondsAt(DateTime(2026, 12, 5, 10, 10, 0)), 300);
  });

  test('a paused session stands still', () {
    final DrawingSession s = make(
      status: SessionStatus.paused,
      pausedAt: DateTime(2026, 12, 5, 10, 10, 0),
    );
    expect(s.elapsedSecondsAt(DateTime(2026, 12, 5, 10, 10, 0)), 600);
    expect(s.elapsedSecondsAt(DateTime(2026, 12, 5, 15, 0, 0)), 600);
  });

  test('a finished session shows its saved length', () {
    final DrawingSession s = make(status: SessionStatus.finished, duration: 1800);
    expect(s.elapsedSecondsAt(DateTime(2030, 1, 1)), 1800);
  });

  test('the time never goes below zero', () {
    final DrawingSession s = make(status: SessionStatus.running);
    expect(s.elapsedSecondsAt(DateTime(2026, 12, 5, 9, 0, 0)), 0);
  });

  test('is active only until it is finished', () {
    expect(make(status: SessionStatus.running).isActive, isTrue);
    expect(make(status: SessionStatus.paused).isActive, isTrue);
    expect(make(status: SessionStatus.finished).isActive, isFalse);
  });

  test('clock text', () {
    expect(formatClock(0), '00:00');
    expect(formatClock(75), '01:15');
    expect(formatClock(3599), '59:59');
    expect(formatClock(3725), '1:02:05');
    expect(formatClock(-5), '00:00');
  });

  test('presets and status text', () {
    expect(timerPresetMinutes, <int>[5, 15, 30, 60]);
    expect(sessionStatusFromText('running'), SessionStatus.running);
    expect(sessionStatusFromText('paused'), SessionStatus.paused);
    expect(sessionStatusFromText('finished'), SessionStatus.finished);
  });
}
