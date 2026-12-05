import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/freeze_repository.dart';
import 'package:sketch_habit/data/repositories/settings_repository.dart';
import 'package:sketch_habit/data/repositories/streak_repository.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sketch_habit/domain/streak/freeze_inventory.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// 2026-12-05 is a Saturday.
const String today = '2026-12-05';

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

Drawing make(String date) {
  return Drawing(
    id: 'd$date',
    title: '',
    imagePath: 'images/d$date.jpg',
    thumbnailPath: null,
    isCompressed: false,
    createdAt: '${date}T10:00:00',
    activityDate: date,
    durationMinutes: 0,
    category: null,
    notes: '',
    isFavorite: false,
  );
}

Matcher freezeError(FreezeError error) {
  return throwsA(
    isA<FreezeException>().having((e) => e.error, 'error', error),
  );
}

void main() {
  sqfliteFfiInit();

  late Database db;
  late DrawingRepository drawings;
  late FreezeRepository freezes;
  late SettingsRepository settings;
  late StreakRepository streaks;

  setUp(() async {
    db = await openTestDb();
    drawings = DrawingRepository(() async => db);
    freezes = FreezeRepository(() async => db);
    settings = SettingsRepository(() async => db);
    streaks = StreakRepository(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  group('settings', () {
    test('defaults', () async {
      final FreezeSettings s = await freezes.loadSettings();
      expect(s.initialFreezes, 2);
      expect(s.maxStoredFreezes, 5);
      expect(s.recoveryWindowDays, 2);
      expect(s.earnEveryStreakDays, 7);
      expect((await freezes.status()).available, 2);
    });

    test('values are saved and kept inside safe limits', () async {
      await freezes.saveSettings(const FreezeSettings(
        initialFreezes: 99,
        maxStoredFreezes: -3,
        recoveryWindowDays: 50,
        earnEveryStreakDays: -1,
      ));
      final FreezeSettings s = await freezes.loadSettings();
      expect(s.initialFreezes, 20);
      expect(s.maxStoredFreezes, 0);
      expect(s.recoveryWindowDays, 7);
      expect(s.earnEveryStreakDays, 0);
    });

    test('rest days can be switched on and off', () async {
      await settings.setRestWeekday(6, true);
      await settings.setRestWeekday(7, true);
      expect(await settings.getRestWeekdays(), <int>{6, 7});
      await settings.setRestWeekday(6, false);
      expect(await settings.getRestWeekdays(), <int>{7});
    });

    test('rest policy defaults to keeping the streak', () async {
      expect(await settings.getRestPreservesStreak(), isTrue);
      await settings.setRestPreservesStreak(false);
      expect(await settings.getRestPreservesStreak(), isFalse);
    });
  });

  group('using a freeze', () {
    setUp(() async {
      await drawings.insertDrawing(make('2026-12-01'));
    });

    test('uses one freeze for one day', () async {
      await freezes.useFreeze('2026-12-03', today: today);
      final FreezeStatus status = await freezes.status();
      expect(status.available, 1);
      expect(status.usedDates, <String>['2026-12-03']);
    });

    test('a freeze does not create a drawing day', () async {
      await freezes.useFreeze('2026-12-03', today: today);
      final rows = await db.query('drawing_activities');
      expect(rows.length, 1);
      final StreakSummary s = await streaks.load(today: today);
      expect(s.result.totalActiveDays, 1);
    });

    test('the same day cannot be frozen twice', () async {
      await freezes.useFreeze('2026-12-03', today: today);
      await expectLater(
        freezes.useFreeze('2026-12-03', today: today),
        freezeError(FreezeError.alreadyFrozen),
      );
      expect((await freezes.status()).available, 1);
    });

    test('a day with a drawing needs no freeze', () async {
      // 12-04 is inside the 2-day recovery window of "today" (12-05).
      await drawings.insertDrawing(make('2026-12-04'));
      await expectLater(
        freezes.useFreeze('2026-12-04', today: today),
        freezeError(FreezeError.alreadyDrawn),
      );
      expect((await freezes.status()).available, 2);
    });

    test('too old for the recovery window', () async {
      await expectLater(
        freezes.useFreeze('2026-12-02', today: today),
        freezeError(FreezeError.tooOld),
      );
    });

    test('a bigger window allows older days', () async {
      await freezes.saveSettings(const FreezeSettings(recoveryWindowDays: 4));
      await freezes.useFreeze('2026-12-02', today: today);
      expect((await freezes.status()).usedDates, <String>['2026-12-02']);
    });

    test('tomorrow is allowed, the day after is not', () async {
      await freezes.useFreeze('2026-12-06', today: today);
      await expectLater(
        freezes.useFreeze('2026-12-07', today: today),
        freezeError(FreezeError.tooEarly),
      );
    });

    test('no freezes left', () async {
      await freezes.saveSettings(const FreezeSettings(initialFreezes: 0));
      await expectLater(
        freezes.useFreeze('2026-12-03', today: today),
        freezeError(FreezeError.noFreezes),
      );
    });

    test('a rest day needs no freeze when rest days keep the streak', () async {
      await settings.setRestWeekday(6, true); // Saturday = 2026-12-05
      await expectLater(
        freezes.useFreeze('2026-12-05', today: today),
        freezeError(FreezeError.restDay),
      );
    });

    test('a rest day can be frozen when rest days are ignored', () async {
      await settings.setRestWeekday(6, true);
      await settings.setRestPreservesStreak(false);
      await freezes.useFreeze('2026-12-05', today: today);
      expect((await freezes.status()).usedDates, <String>['2026-12-05']);
    });

    test('a bad date is rejected', () async {
      await expectLater(
        freezes.useFreeze('not-a-date', today: today),
        freezeError(FreezeError.invalidDate),
      );
    });

    test('a freeze really keeps the streak alive', () async {
      await drawings.insertDrawing(make('2026-12-02'));
      await drawings.insertDrawing(make('2026-12-04'));
      await drawings.insertDrawing(make('2026-12-05'));
      // 12-03 was missed. Freeze it.
      await freezes.useFreeze('2026-12-03', today: today);

      final StreakSummary s = await streaks.load(today: today);
      expect(s.result.currentStreak, 4); // 12-01, 12-02, 12-04, 12-05
      expect(s.result.totalActiveDays, 4);
      expect(s.result.currentStreakCalendarDays, 5);
    });
  });

  test('nothing to protect before the first drawing', () async {
    await expectLater(
      freezes.useFreeze('2026-12-04', today: today),
      freezeError(FreezeError.nothingToProtect),
    );
  });

  group('earning freezes', () {
    Future<void> sevenDayStreak() async {
      for (final String date in <String>[
        '2026-11-29',
        '2026-11-30',
        '2026-12-01',
        '2026-12-02',
        '2026-12-03',
        '2026-12-04',
        '2026-12-05',
      ]) {
        await drawings.insertDrawing(make(date));
      }
    }

    test('a 7 day streak earns one freeze, only once', () async {
      await sevenDayStreak();
      final StreakSummary s = await streaks.load(today: today);
      expect(s.result.currentStreak, 7);

      await freezes.awardEarnedFreezes(s.result);
      await freezes.awardEarnedFreezes(s.result);

      final FreezeStatus status = await freezes.status();
      expect(status.earnedCount, 1);
      expect(status.available, 3);
    });

    test('earning can be switched off', () async {
      await freezes.saveSettings(const FreezeSettings(earnEveryStreakDays: 0));
      await sevenDayStreak();
      final StreakSummary s = await streaks.load(today: today);
      await freezes.awardEarnedFreezes(s.result);
      expect((await freezes.status()).earnedCount, 0);
    });

    test('stored freezes never go above the maximum', () async {
      await freezes.saveSettings(const FreezeSettings(maxStoredFreezes: 2));
      await sevenDayStreak();
      final StreakSummary s = await streaks.load(today: today);
      await freezes.awardEarnedFreezes(s.result);
      expect((await freezes.status()).available, 2);
    });

    test('a short streak earns nothing', () async {
      await drawings.insertDrawing(make('2026-12-05'));
      final StreakSummary s = await streaks.load(today: today);
      await freezes.awardEarnedFreezes(s.result);
      expect((await freezes.status()).earnedCount, 0);
    });
  });
}
