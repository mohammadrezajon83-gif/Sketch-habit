import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// The few things the app needs from the phone's notification system.
/// (A fake version is used in tests.)
abstract class NotificationGateway {
  Future<void> init();

  /// Asks the user for permission (Android 13 and newer). true = allowed.
  Future<bool> requestPermission();

  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String channel,
  });

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channel,
  });

  Future<void> cancel(int id);
}

class LocalNotificationGateway implements NotificationGateway {
  // Created only when first needed.
  late final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const String remindersChannel = 'reminders';
  static const String timerChannel = 'timer';

  @override
  Future<void> init() async {
    if (_ready) return;
    const AndroidInitializationSettings android =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(const InitializationSettings(android: android));
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    await init();
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final bool? granted = await android?.requestNotificationsPermission();
    return granted ?? false;
  }

  NotificationDetails _details(String channel) {
    final bool isTimer = channel == timerChannel;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        isTimer ? 'Drawing timer' : 'Gentle reminders',
        channelDescription: isTimer
            ? 'Tells you when your timer goal is reached'
            : 'Friendly reminders to draw',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String channel,
  }) async {
    await init();
    // The exact moment is given in UTC, so the right instant is used
    // whatever the phone's time zone is. Each reminder is a single
    // notification, so daylight saving time cannot move it.
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(at, tz.UTC),
      _details(channel),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channel,
  }) async {
    await init();
    await _plugin.show(id, title, body, _details(channel));
  }

  @override
  Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
  }
}
