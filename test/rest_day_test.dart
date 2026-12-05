import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/settings_repository.dart';
import 'package:sketch_habit/domain/streak/rest_day_rules.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// 2026-12-05 is a Saturday. That week runs 2026-11-30 .. 2026-12-06.
const String saturday = '2026-12-05';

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

Matcher restError(RestDayError error) {
  return throwsA(isA<RestDayException>().having((e) => e.error, 'error', error));
}

void main() {
  sqfliteFfiInit();

  group('rules (pure)', () {
    test('a later day of this week is allowed', () {
      expect(
        checkRestDayChoice(
          date: '2026-12-06',
          today: saturday,
          weekAlreadyHasRestDay: false,
        ),
        isNull,
      );
    });

    test('today is allowed', () {
      expect(
        checkRestDayChoice(
          date: saturday,
          today: saturday,
          weekAlreadyHasRestDay: false,
        ),
        isNull,
      );
    });

    test('a day that is already past is not allowed', () {
      expect(
        checkRestDayChoice(
          date: '2026-12-04',
          today: saturday,
          weekAlreadyHasRestDay: false,
        ),
        RestDayError.pastDay,
      );
    });

    test('a day of another week is not allowed', () {
      expect(
        checkRestDayChoice(
          date: '2026-12-07',
          today: saturday,
          weekAlreadyHasRestDay: false,
        ),
        RestDayError.notThisWeek,
      );
    });

    test('a second rest day in the same week is locked', () {
      expect(
        checkRestDayChoice(
          date: '2026-12-06',
          today: saturday,
          weekAlreadyHasRestDay: true,
        ),
        RestDayError.alreadyChosen,
      );
    });

    test('a bad date is rejected', () {
      expect(
        checkRestDayChoice(
          date: 'nope',
          today: saturday,
          weekAlreadyHasRestDay: false,
        ),
        RestDayError.invalidDate,
      );
    });
  });

  group('saving the choice', () {
    late Database db;
    late SettingsRepository settings;

    setUp(() async {
      db = await openTestDb();
      settings = SettingsRepository(() async => db);
    });

    tearDown(() async {
      await db.close();
    });

    test('one rest day is saved for the week', () async {
      await settings.chooseRestDate('2026-12-06', today: saturday);
      expect(await settings.getRestDateForWeek('2026-11-30'), '2026-12-06');
      expect(await settings.getRestDates(), <String>{'2026-12-06'});
    });

    test('it cannot be changed during the same week', () async {
      await settings.chooseRestDate('2026-12-06', today: saturday);
      await expectLater(
        settings.chooseRestDate(saturday, today: saturday),
        restError(RestDayError.alreadyChosen),
      );
      expect(await settings.getRestDates(), <String>{'2026-12-06'});
    });

    test('a past day of this week is refused', () async {
      await expectLater(
        settings.chooseRestDate('2026-12-02', today: saturday),
        restError(RestDayError.pastDay),
      );
      expect(await settings.getRestDates(), isEmpty);
    });

    test('a day of next week is refused', () async {
      await expectLater(
        settings.chooseRestDate('2026-12-08', today: saturday),
        restError(RestDayError.notThisWeek),
      );
    });

    test('a bad date is refused', () async {
      await expectLater(
        settings.chooseRestDate('nope', today: saturday),
        restError(RestDayError.invalidDate),
      );
    });

    test('when the new week starts, a new rest day can be chosen', () async {
      await settings.chooseRestDate('2026-12-06', today: saturday);
      // Monday 2026-12-07 starts a new week.
      await settings.chooseRestDate('2026-12-09', today: '2026-12-07');
      expect(await settings.getRestDates(), <String>{'2026-12-06', '2026-12-09'});
      expect(await settings.getRestDateForWeek('2026-12-07'), '2026-12-09');
    });

    test('a week without a choice returns null', () async {
      expect(await settings.getRestDateForWeek('2026-11-30'), isNull);
    });
  });
}
