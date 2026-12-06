import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/session_repository.dart';
import 'package:sketch_habit/data/repositories/stats_repository.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sketch_habit/domain/sessions/drawing_session.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

Drawing makeDrawing(String id, {String date = '2026-12-05', int minutes = 0}) {
  return Drawing(
    id: id,
    title: '',
    imagePath: 'images/$id.jpg',
    thumbnailPath: null,
    isCompressed: false,
    createdAt: '${date}T10:00:00',
    activityDate: date,
    durationMinutes: minutes,
    category: null,
    notes: '',
    isFavorite: false,
  );
}

Matcher sessionError(SessionError error) {
  return throwsA(
    isA<SessionException>().having((e) => e.error, 'error', error),
  );
}

void main() {
  sqfliteFfiInit();

  late Database db;
  late SessionRepository sessions;
  late DrawingRepository drawings;
  DateTime clock = DateTime(2026, 12, 5, 10, 0, 0);

  setUp(() async {
    db = await openTestDb();
    clock = DateTime(2026, 12, 5, 10, 0, 0);
    sessions = SessionRepository(() async => db, now: () => clock);
    drawings = DrawingRepository(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('nothing is active at first', () async {
    expect(await sessions.getActive(), isNull);
  });

  test('start saves the start time, the date and the goal', () async {
    final DrawingSession s = await sessions.start(goalSeconds: 1800);
    expect(s.status, SessionStatus.running);
    expect(s.activityDate, '2026-12-05');
    expect(s.goalSeconds, 1800);
    expect(s.startedAt, DateTime(2026, 12, 5, 10, 0, 0));
  });

  test('time is calculated from the saved start time', () async {
    await sessions.start();
    final DrawingSession s = (await sessions.getActive())!;
    expect(s.elapsedSecondsAt(DateTime(2026, 12, 5, 10, 25, 0)), 1500);
  });

  test('pausing stops the time, resuming continues it', () async {
    await sessions.start();

    clock = DateTime(2026, 12, 5, 10, 10, 0);
    final DrawingSession paused = await sessions.pause();
    expect(paused.status, SessionStatus.paused);
    expect(paused.elapsedSecondsAt(DateTime(2026, 12, 5, 10, 30, 0)), 600);

    clock = DateTime(2026, 12, 5, 10, 30, 0);
    final DrawingSession resumed = await sessions.resume();
    expect(resumed.status, SessionStatus.running);
    expect(resumed.pausedTotalSeconds, 1200);
    // 40 minutes passed since the start, 20 of them paused.
    expect(resumed.elapsedSecondsAt(DateTime(2026, 12, 5, 10, 40, 0)), 1200);
  });

  test('stop saves the length', () async {
    await sessions.start();
    clock = DateTime(2026, 12, 5, 10, 45, 0);
    final DrawingSession finished = await sessions.stop();
    expect(finished.status, SessionStatus.finished);
    expect(finished.durationSeconds, 2700);
    expect(await sessions.getActive(), isNull);
  });

  test('stopping while paused does not count the pause', () async {
    await sessions.start();
    clock = DateTime(2026, 12, 5, 10, 10, 0);
    await sessions.pause();
    clock = DateTime(2026, 12, 5, 11, 0, 0);
    final DrawingSession finished = await sessions.stop();
    expect(finished.durationSeconds, 600);
  });

  test('a session that crosses midnight keeps its start date', () async {
    clock = DateTime(2026, 12, 5, 23, 50, 0);
    await sessions.start();
    clock = DateTime(2026, 12, 6, 0, 10, 0);
    final DrawingSession finished = await sessions.stop();
    expect(finished.activityDate, '2026-12-05');
    expect(finished.durationSeconds, 1200);
  });

  test('the timer survives an app restart', () async {
    await sessions.start(goalSeconds: 900);
    clock = DateTime(2026, 12, 5, 10, 5, 0);
    await sessions.pause();

    // A brand new repository, like after the app was closed and reopened.
    final SessionRepository afterRestart =
        SessionRepository(() async => db, now: () => clock);
    final DrawingSession s = (await afterRestart.getActive())!;
    expect(s.status, SessionStatus.paused);
    expect(s.goalSeconds, 900);
    expect(s.elapsedSecondsAt(DateTime(2026, 12, 5, 18, 0, 0)), 300);
  });

  test('only one session can be active', () async {
    await sessions.start();
    await expectLater(sessions.start(), sessionError(SessionError.alreadyActive));
  });

  test('reset throws the session away', () async {
    await sessions.start();
    await sessions.reset();
    expect(await sessions.getActive(), isNull);
    expect((await db.query('drawing_sessions')).length, 0);
  });

  test('wrong actions are refused', () async {
    await expectLater(sessions.pause(), sessionError(SessionError.notActive));
    await expectLater(sessions.stop(), sessionError(SessionError.notActive));
    await sessions.start();
    await expectLater(sessions.resume(), sessionError(SessionError.notPaused));
    await sessions.pause();
    await expectLater(sessions.pause(), sessionError(SessionError.notRunning));
  });

  test('the summary can fix the time and add notes', () async {
    final DrawingSession started = await sessions.start();
    clock = DateTime(2026, 12, 5, 20, 0, 0); // forgot to stop
    await sessions.stop();

    await sessions.saveSummary(
      started.id,
      durationSeconds: 3600,
      notes: 'Worked on hands',
    );
    final DrawingSession s = (await sessions.getById(started.id))!;
    expect(s.durationSeconds, 3600);
    expect(s.notes, 'Worked on hands');
  });

  test('drawings can be attached and detached', () async {
    final DrawingSession s = await sessions.start();
    await drawings.insertDrawing(makeDrawing('a'));
    await drawings.insertDrawing(makeDrawing('b'));

    await sessions.attachDrawings(s.id, <String>['a', 'b']);
    expect((await sessions.getDrawings(s.id)).map((d) => d.id).toList(),
        <String>['a', 'b']);

    await sessions.attachDrawings(s.id, <String>['b']);
    expect((await sessions.getDrawings(s.id)).map((d) => d.id).toList(),
        <String>['b']);
    // The detached drawing still exists.
    expect(await drawings.getById('a'), isNotNull);

    await sessions.attachDrawings(s.id, <String>[]);
    expect(await sessions.getDrawings(s.id), isEmpty);
  });

  test('a new drawing can be saved straight into a session', () async {
    final DrawingSession s = await sessions.start();
    await drawings.insertDrawing(
      Drawing(
        id: 'x',
        title: '',
        imagePath: 'images/x.jpg',
        thumbnailPath: null,
        isCompressed: false,
        createdAt: '2026-12-05T10:00:00',
        activityDate: '2026-12-05',
        durationMinutes: 0,
        category: null,
        notes: '',
        isFavorite: false,
        sessionId: s.id,
      ),
    );
    expect((await sessions.getDrawings(s.id)).length, 1);
    expect((await drawings.getById('x'))!.sessionId, s.id);
  });

  test('session time is added to the totals and never counted twice', () async {
    final DrawingSession s = await sessions.start();
    clock = DateTime(2026, 12, 5, 10, 30, 0);
    await sessions.stop();

    // This drawing says "30 minutes", but it belongs to the 30 minute session.
    await drawings.insertDrawing(makeDrawing('a', minutes: 30));
    await sessions.attachDrawings(s.id, <String>['a']);

    final StatsRepository stats = StatsRepository(() async => db);
    final StatsSnapshot snapshot = await stats.load(today: '2026-12-05');
    expect(snapshot.totalSessions, 1);
    expect(snapshot.totalMinutes, closeTo(30, 0.001));
  });

  test('a session alone does not make an active drawing day', () async {
    await sessions.start();
    clock = DateTime(2026, 12, 5, 10, 30, 0);
    await sessions.stop();
    expect((await db.query('drawing_activities')).length, 0);
  });
}
