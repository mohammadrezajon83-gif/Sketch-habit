import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/services/notification_gateway.dart';
import 'package:sketch_habit/services/reminder_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class Scheduled {
  Scheduled(this.at, this.body, this.channel);

  final DateTime at;
  final String body;
  final String channel;
}

class FakeGateway implements NotificationGateway {
  bool permission = true;
  final Map<int, Scheduled> scheduled = <int, Scheduled>{};
  final List<int> cancelled = <int>[];
  final List<String> shown = <String>[];

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String channel,
  }) async {
    scheduled[id] = Scheduled(at, body, channel);
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channel,
  }) async {
    shown.add(body);
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }
}

Future<Database> openTestDb() {
  return databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: latestSchemaVersion,
      singleInstance: false,
      onConfigure: AppDatabase.configure,
      onCreate: AppDatabase.create,
      onUpgrade: AppDatabase.upgrade,
    ),
  );
}

// 2026-12-05 is a Saturday.
final DateTime morning = DateTime(2026, 12, 5, 10, 0);
final DateTime evening = DateTime(2026, 12, 5, 21, 0);

void main() {
  sqfliteFfiInit();

  group('the plan (pure)', () {
    const ReminderSettings on = ReminderSettings(enabled: true);

    test('nothing when reminders are off', () {
      expect(
        planReminders(
          settings: const ReminderSettings(),
          now: morning,
          drawnToday: false,
        ),
        isEmpty,
      );
    });

    test('28 days ahead, at the chosen time, with stable ids', () {
      final plan = planReminders(settings: on, now: morning, drawnToday: false);
      expect(plan.length, 28);
      expect(plan.first.id, 1000);
      expect(plan.first.at, DateTime(2026, 12, 5, 20, 0));
      expect(plan.last.id, 1027);
      expect(plan.last.at, DateTime(2027, 1, 1, 20, 0));
    });

    test('a time that already passed today is skipped', () {
      final plan = planReminders(settings: on, now: evening, drawnToday: false);
      expect(plan.length, 27);
      expect(plan.first.id, 1001);
    });

    test('no reminder today when you already drew today', () {
      final plan = planReminders(settings: on, now: morning, drawnToday: true);
      expect(plan.length, 27);
      expect(plan.first.id, 1001);
    });

    test('only on the chosen days', () {
      final plan = planReminders(
        settings: const ReminderSettings(enabled: true, days: <int>{1, 7}),
        now: morning,
        drawnToday: false,
      );
      expect(plan.length, 8);
      expect(plan.every((r) => r.at.weekday == 1 || r.at.weekday == 7), isTrue);
    });

    test('no days chosen means no reminders', () {
      expect(
        planReminders(
          settings: const ReminderSettings(enabled: true, days: <int>{}),
          now: morning,
          drawnToday: false,
        ),
        isEmpty,
      );
    });

    test('your own message is used', () {
      final plan = planReminders(
        settings: const ReminderSettings(enabled: true, message: '  Draw a cat!  '),
        now: morning,
        drawnToday: false,
      );
      expect(plan.every((r) => r.message == 'Draw a cat!'), isTrue);
    });

    test('otherwise gentle messages that change from day to day', () {
      final plan = planReminders(settings: on, now: morning, drawnToday: false);
      final Set<String> used = plan.map((r) => r.message).toSet();
      expect(used.length, greaterThan(1));
      expect(defaultReminderMessages.toSet().containsAll(used), isTrue);
      expect(defaultReminderMessages, contains('Your sketchbook is waiting for you.'));
      expect(defaultReminderMessages,
          contains('Keep your creative streak alive with a quick sketch.'));
    });
  });

  group('the service', () {
    late Database db;
    late FakeGateway gateway;
    late ReminderService service;
    DateTime clock = morning;

    setUp(() async {
      db = await openTestDb();
      gateway = FakeGateway();
      clock = morning;
      service = ReminderService(
        dbProvider: () async => db,
        gateway: gateway,
        now: () => clock,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('the defaults: off, 20:00, every day', () async {
      final ReminderSettings s = await service.load();
      expect(s.enabled, isFalse);
      expect(s.hour, 20);
      expect(s.minute, 0);
      expect(s.days, <int>{1, 2, 3, 4, 5, 6, 7});
      expect(s.message, '');
      expect(s.timerNotification, isTrue);
    });

    test('settings are saved and read back', () async {
      await service.save(const ReminderSettings(
        enabled: true,
        hour: 7,
        minute: 45,
        days: <int>{1, 3},
        message: '  Good morning  ',
        timerNotification: false,
      ));
      final ReminderSettings s = await service.load();
      expect(s.enabled, isTrue);
      expect(s.hour, 7);
      expect(s.minute, 45);
      expect(s.days, <int>{1, 3});
      expect(s.message, 'Good morning');
      expect(s.timerNotification, isFalse);
    });

    test('nothing is sent while reminders are off', () async {
      await service.refresh();
      expect(gateway.scheduled, isEmpty);
    });

    test('switching on schedules the reminders', () async {
      expect(await service.enable(), isTrue);
      expect(gateway.scheduled.length, 28);
      expect(gateway.scheduled.values.every((s) => s.channel == 'reminders'), isTrue);
      expect((await service.load()).enabled, isTrue);
    });

    test('when permission is refused, reminders stay off', () async {
      gateway.permission = false;
      expect(await service.enable(), isFalse);
      expect((await service.load()).enabled, isFalse);
      expect(gateway.scheduled, isEmpty);
    });

    test('switching off removes every planned reminder', () async {
      await service.enable();
      expect(gateway.scheduled, isNotEmpty);
      await service.save((await service.load()).copyWith(enabled: false));
      expect(gateway.scheduled, isEmpty);
    });

    test('the old plan is replaced, not added to', () async {
      await service.enable();
      gateway.cancelled.clear();
      await service.save((await service.load()).copyWith(hour: 9, minute: 30));
      expect(gateway.cancelled.toSet(), containsAll(<int>{1000, 1013, 1027}));
      expect(gateway.scheduled.length, 28 - 1); // 09:30 today has passed
      expect(gateway.scheduled.values.first.at.hour, 9);
    });

    test('drawing today removes today\'s reminder', () async {
      await service.enable();
      expect(gateway.scheduled.containsKey(1000), isTrue);

      await db.insert('drawing_activities', <String, Object?>{
        'activity_date': '2026-12-05',
        'created_at': '2026-12-05T10:00:00',
      });
      await service.refresh();
      expect(gateway.scheduled.containsKey(1000), isFalse);
      expect(gateway.scheduled.containsKey(1001), isTrue);
    });

    test('a test notification is shown right away', () async {
      await service.sendTest();
      expect(gateway.shown.length, 1);
    });

    test('wrong saved values fall back to safe ones', () async {
      await db.insert('app_settings', <String, Object?>{'key': 'reminders_hour', 'value': '99'});
      await db.insert('app_settings', <String, Object?>{'key': 'reminders_days', 'value': '0,8,3,x'});
      final ReminderSettings s = await service.load();
      expect(s.hour, 20);
      expect(s.days, <int>{3});
    });
  });

  group('timer goal alert', () {
    late Database db;
    late FakeGateway gateway;
    late ReminderService service;

    setUp(() async {
      db = await openTestDb();
      gateway = FakeGateway();
      service = ReminderService(
        dbProvider: () async => db,
        gateway: gateway,
        now: () => morning,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('is planned for the moment the goal is reached', () async {
      final DateTime goal = morning.add(const Duration(minutes: 30));
      await service.scheduleTimerGoal(goal);
      final Scheduled s = gateway.scheduled[timerGoalId]!;
      expect(s.at, goal);
      expect(s.channel, 'timer');
      expect(s.body, timerGoalMessage);
    });

    test('a goal that is already reached is not planned', () async {
      await service.scheduleTimerGoal(morning.subtract(const Duration(minutes: 1)));
      expect(gateway.scheduled, isEmpty);
    });

    test('nothing when the user switched it off', () async {
      await service.save(const ReminderSettings(timerNotification: false));
      await service.scheduleTimerGoal(morning.add(const Duration(minutes: 30)));
      expect(gateway.scheduled, isEmpty);
    });

    test('it can be cancelled (pause, stop, reset)', () async {
      await service.scheduleTimerGoal(morning.add(const Duration(minutes: 30)));
      await service.cancelTimerGoal();
      expect(gateway.scheduled, isEmpty);
      expect(gateway.cancelled, contains(timerGoalId));
    });

    test('goal alerts do not touch the daily reminders', () async {
      await service.enable();
      final int before = gateway.scheduled.length;
      await service.scheduleTimerGoal(morning.add(const Duration(minutes: 30)));
      expect(gateway.scheduled.length, before + 1);
      await service.cancelTimerGoal();
      expect(gateway.scheduled.length, before);
    });
  });
}
