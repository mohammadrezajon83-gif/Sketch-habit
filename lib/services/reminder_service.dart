import 'package:sqflite/sqflite.dart';

import '../core/utils/date_utils.dart';
import '../data/repositories/drawing_repository.dart';
import '../data/repositories/settings_repository.dart';
import 'notification_gateway.dart';

/// Messages used when the user did not write their own. Always gentle.
const List<String> defaultReminderMessages = <String>[
  'Your sketchbook is waiting for you.',
  'Keep your creative streak alive with a quick sketch.',
  'A few minutes of drawing is enough today.',
  'Pick up your pencil. Even one small sketch counts.',
];

const String reminderTitle = 'Sketch Habit';

/// Message shown when a timer goal is reached while the app is closed.
const String timerGoalMessage =
    'Goal reached! Stop and save your session when you are ready.';

class ReminderSettings {
  const ReminderSettings({
    this.enabled = false,
    this.hour = 20,
    this.minute = 0,
    this.days = const <int>{1, 2, 3, 4, 5, 6, 7},
    this.message = '',
    this.timerNotification = true,
  });

  /// Off until the user switches it on. Nothing is sent while off.
  final bool enabled;
  final int hour;
  final int minute;

  /// Monday = 1 ... Sunday = 7.
  final Set<int> days;

  /// The user's own message. Empty means: use the gentle default messages.
  final String message;

  /// Tell the user when a timer goal is reached (even if the app is closed).
  final bool timerNotification;

  ReminderSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    Set<int>? days,
    String? message,
    bool? timerNotification,
  }) {
    return ReminderSettings(
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      days: days ?? this.days,
      message: message ?? this.message,
      timerNotification: timerNotification ?? this.timerNotification,
    );
  }
}

class PlannedReminder {
  const PlannedReminder(this.id, this.at, this.message);

  final int id;
  final DateTime at;
  final String message;
}

/// First id of the daily reminders. Day 0 (today) is 1000, day 1 is 1001...
const int reminderIdBase = 1000;

/// How many days ahead reminders are planned. The plan is made again every
/// time the app is used.
const int reminderDaysAhead = 28;

/// The id of the timer goal notification.
const int timerGoalId = 1;

/// Which reminders to schedule. Pure and testable.
/// - nothing when reminders are off
/// - only on the chosen weekdays, at the chosen time
/// - never in the past
/// - not today if you already drew today
List<PlannedReminder> planReminders({
  required ReminderSettings settings,
  required DateTime now,
  required bool drawnToday,
}) {
  if (!settings.enabled || settings.days.isEmpty) return <PlannedReminder>[];
  final String custom = settings.message.trim();
  final List<PlannedReminder> result = <PlannedReminder>[];
  for (int i = 0; i < reminderDaysAhead; i++) {
    final DateTime day = DateTime(now.year, now.month, now.day + i);
    final DateTime at = DateTime(day.year, day.month, day.day, settings.hour, settings.minute);
    if (!at.isAfter(now)) continue;
    if (i == 0 && drawnToday) continue;
    if (!settings.days.contains(day.weekday)) continue;
    final int dateNumber = int.parse(dateKeyFromDate(day).replaceAll('-', ''));
    result.add(
      PlannedReminder(
        reminderIdBase + i,
        at,
        custom.isNotEmpty
            ? custom
            : defaultReminderMessages[dateNumber % defaultReminderMessages.length],
      ),
    );
  }
  return result;
}

/// Gentle reminders and the timer goal notification. Everything is local.
class ReminderService {
  ReminderService({
    required this.dbProvider,
    required this.gateway,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DatabaseProvider dbProvider;
  final NotificationGateway gateway;
  final DateTime Function() _now;

  static const String _kEnabled = 'reminders_enabled';
  static const String _kHour = 'reminders_hour';
  static const String _kMinute = 'reminders_minute';
  static const String _kDays = 'reminders_days';
  static const String _kMessage = 'reminders_message';
  static const String _kTimer = 'reminders_timer_goal';

  Future<ReminderSettings> load() async {
    final Database db = await dbProvider();
    const ReminderSettings d = ReminderSettings();
    final String? daysText = await SettingsStore.get(db, _kDays);
    final Set<int> days = daysText == null
        ? d.days
        : daysText
            .split(',')
            .map(int.tryParse)
            .whereType<int>()
            .where((int v) => v >= 1 && v <= 7)
            .toSet();
    int hour = await SettingsStore.getInt(db, _kHour, d.hour);
    int minute = await SettingsStore.getInt(db, _kMinute, d.minute);
    if (hour < 0 || hour > 23) hour = d.hour;
    if (minute < 0 || minute > 59) minute = d.minute;
    return ReminderSettings(
      enabled: await SettingsStore.get(db, _kEnabled) == '1',
      hour: hour,
      minute: minute,
      days: days,
      message: await SettingsStore.get(db, _kMessage) ?? '',
      timerNotification: await SettingsStore.get(db, _kTimer) != '0',
    );
  }

  /// Saves the settings and makes the phone match them.
  Future<void> save(ReminderSettings s) async {
    final Database db = await dbProvider();
    await SettingsStore.set(db, _kEnabled, s.enabled ? '1' : '0');
    await SettingsStore.set(db, _kHour, '${s.hour}');
    await SettingsStore.set(db, _kMinute, '${s.minute}');
    final List<int> days = s.days.toList()..sort();
    await SettingsStore.set(db, _kDays, days.join(','));
    await SettingsStore.set(db, _kMessage, s.message.trim());
    await SettingsStore.set(db, _kTimer, s.timerNotification ? '1' : '0');
    await refresh();
  }

  /// Switches reminders on. Asks for permission first. Returns false (and
  /// stays off) when the user says no.
  Future<bool> enable() async {
    final bool allowed = await gateway.requestPermission();
    if (!allowed) return false;
    await save((await load()).copyWith(enabled: true));
    return true;
  }

  /// Plans the next reminders again (call when the app starts, comes back,
  /// or when a drawing is saved).
  Future<void> refresh() async {
    final ReminderSettings s = await load();
    final DateTime now = _now();

    // Remove the old plan first, so nothing old stays behind.
    for (int i = 0; i < reminderDaysAhead; i++) {
      await gateway.cancel(reminderIdBase + i);
    }
    if (!s.enabled) return;

    final Database db = await dbProvider();
    final List<Map<String, Object?>> today = await db.query(
      'drawing_activities',
      where: 'activity_date = ?',
      whereArgs: <Object?>[todayKey(now)],
      limit: 1,
    );
    for (final PlannedReminder r in planReminders(
      settings: s,
      now: now,
      drawnToday: today.isNotEmpty,
    )) {
      await gateway.schedule(
        id: r.id,
        at: r.at,
        title: reminderTitle,
        body: r.message,
        channel: LocalNotificationGateway.remindersChannel,
      );
    }
  }

  Future<void> sendTest() async {
    await gateway.showNow(
      id: 2,
      title: reminderTitle,
      body: defaultReminderMessages.first,
      channel: LocalNotificationGateway.remindersChannel,
    );
  }

  /// Timer goal: tell the user at [at] (if they want that).
  Future<void> scheduleTimerGoal(DateTime at) async {
    final ReminderSettings s = await load();
    if (!s.timerNotification) return;
    await gateway.cancel(timerGoalId);
    if (!at.isAfter(_now())) return;
    await gateway.schedule(
      id: timerGoalId,
      at: at,
      title: reminderTitle,
      body: timerGoalMessage,
      channel: LocalNotificationGateway.timerChannel,
    );
  }

  Future<void> cancelTimerGoal() => gateway.cancel(timerGoalId);
}
