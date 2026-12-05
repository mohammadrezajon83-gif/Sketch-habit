import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/freeze_repository.dart';
import 'package:sketch_habit/data/repositories/streak_repository.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sketch_habit/domain/streak/freeze_inventory.dart';
import 'package:sketch_habit/domain/streak/freeze_rules.dart';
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
  late StreakRepository streaks;

  setUp(() async {
    db = await openTestDb();
    drawings = DrawingRepository(() async => db);
    streaks = StreakRepository(() async => db);

    // A clock that moves one second forward on every call, so the order of
    // "earned" and "used" is always the same in every test run.
    int ticks = 0;
    freezes = FreezeRepository(
      () async => db,
      now: () {
        ticks += 1;
        return DateTime(2026, 12, 5, 12).add(Duration(seconds: ticks));
      },
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('the rules are the ones we decided', () {
    expect(FreezeRules.startingFreezes, 3);
    expect(FreezeRules.baseMaxFreezes, 3);
    expect(FreezeRules.bonusMaxFreezes, 5);
    expect(FreezeRules.bonusUnlockStreakDays, 30);
    expect(FreezeRules.earnEveryStreakDays, 7);
    expect(FreezeRules.recoveryWindowDays, 2);
  });

  test('you start with 3 freezes and a limit of 3', () async {
    final FreezeStatus s = await freezes.status();
    expect(s.available, 3);
    expect(s.maxStored, 3);
    expect(s.bonusUnlocked, isFalse);
    expect(s.earnedCount, 0);
  });

  group('using a freeze', () {
    setUp(() async {
      await drawings.insertDrawing(make('2026-12-01'));
    });

    test('uses one freeze for one day', () async {
      await freezes.useFreeze('2026-12-03', today: today);
      final FreezeStatus status = await freezes.status();
      expect(status.available, 2);
      expect(status.usedDates, <String>['2026-12-03']);
    });

    test('a freeze does not create a drawing day', () async {
      await freezes.useFreeze('2026-12-03', today: today);
      expect((await db.query('drawing_activities')).length, 1);
      final StreakSummary s = await streaks.load(today: today);
      expect(s.result.totalActiveDays, 1);
    });

    test('the same day cannot be frozen twice', () async {
      await freezes.useFreeze('2026-12-03', today: today);
      await expectLater(
        freezes.useFreeze('2026-12-03', today: today),
        freezeError(FreezeError.alreadyFrozen),
      );
      expect((await freezes.status()).available, 2);
    });

    test('a day with a drawing needs no freeze', () async {
      // 12-04 is inside the 2-day recovery window of "today" (12-05).
      await drawings.insertDrawing(make('2026-12-04'));
      await expectLater(
        freezes.useFreeze('2026-12-04', today: today),
        freezeError(FreezeError.alreadyDrawn),
      );
      expect((await freezes.status()).available, 3);
    });

    test('too old for the recovery window', () async {
      await expectLater(
        freezes.useFreeze('2026-12-02', today: today),
        freezeError(FreezeError.tooOld),
      );
    });

    test('tomorrow is allowed, the day after is not', () async {
      await freezes.useFreeze('2026-12-06', today: today);
      await expectLater(
        freezes.useFreeze('2026-12-07', today: today),
        freezeError(FreezeError.tooEarly),
      );
    });

    test('after 3 freezes there are none left', () async {
      await freezes.useFreeze('2026-12-03', today: today);
      await freezes.useFreeze('2026-12-04', today: today);
      await freezes.useFreeze('2026-12-05', today: today);
      expect((await freezes.status()).available, 0);
      await expectLater(
        freezes.useFreeze('2026-12-06', today: today),
        freezeError(FreezeError.noFreezes),
      );
    });

    test('a rest day needs no freeze', () async {
      await db.insert('weekly_rest_days', <String, Object?>{
        'week_start': '2026-11-30',
        'rest_date': '2026-12-05',
        'chosen_at': '2026-12-01T08:00:00',
      });
      await expectLater(
        freezes.useFreeze('2026-12-05', today: today),
        freezeError(FreezeError.restDay),
      );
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

    test('7 streak days earn one freeze, only once', () async {
      await sevenDayStreak();
      // Use one first (tomorrow), so there is room to earn one back.
      await freezes.useFreeze('2026-12-06', today: today);
      expect((await freezes.status()).available, 2);

      final StreakSummary s = await streaks.load(today: today);
      expect(s.result.currentStreak, 7);

      await freezes.awardEarnedFreezes(s.result, longestRecord: 7);
      await freezes.awardEarnedFreezes(s.result, longestRecord: 7);

      final FreezeStatus status = await freezes.status();
      expect(status.earnedCount, 1);
      expect(status.available, 3);
    });

    test('earned freezes above the limit of 3 are not stored', () async {
      await sevenDayStreak();
      final StreakSummary s = await streaks.load(today: today);
      await freezes.awardEarnedFreezes(s.result, longestRecord: 7);
      expect((await freezes.status()).available, 3);
    });

    test('a short streak earns nothing', () async {
      await drawings.insertDrawing(make('2026-12-05'));
      final StreakSummary s = await streaks.load(today: today);
      await freezes.awardEarnedFreezes(s.result, longestRecord: 1);
      expect((await freezes.status()).earnedCount, 0);
    });

    test('a 30 day streak unlocks the limit of 5', () async {
      await sevenDayStreak();
      final StreakSummary s = await streaks.load(today: today);

      await freezes.awardEarnedFreezes(s.result, longestRecord: 30);

      final FreezeStatus status = await freezes.status();
      expect(status.bonusUnlocked, isTrue);
      expect(status.maxStored, 5);
      // The reward gives room, not freezes: 3 + the one earned after unlock.
      expect(status.available, 4);
    });

    test('the bigger limit stays after the streak breaks', () async {
      await sevenDayStreak();
      final StreakSummary s = await streaks.load(today: today);
      await freezes.awardEarnedFreezes(s.result, longestRecord: 30);
      // Later the streak is short again, but the longest record is 30.
      await freezes.awardEarnedFreezes(s.result, longestRecord: 30);
      expect((await freezes.status()).maxStored, 5);
    });

    test('before 30 days the limit stays 3', () async {
      await sevenDayStreak();
      final StreakSummary s = await streaks.load(today: today);
      await freezes.awardEarnedFreezes(s.result, longestRecord: 29);
      expect((await freezes.status()).maxStored, 3);
      expect((await freezes.status()).bonusUnlocked, isFalse);
    });
  });
}
