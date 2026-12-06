import 'package:flutter_test/flutter_test.dart';
import 'package:sketch_habit/data/database/app_database.dart';
import 'package:sketch_habit/data/database/schema_migrations.dart';
import 'package:sketch_habit/data/repositories/drawing_repository.dart';
import 'package:sketch_habit/data/repositories/prompt_repository.dart';
import 'package:sketch_habit/domain/drawing_options.dart';
import 'package:sketch_habit/domain/models/drawing.dart';
import 'package:sketch_habit/domain/prompts/builtin_prompts.dart';
import 'package:sketch_habit/domain/prompts/prompt.dart';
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

Drawing makeDrawing(String id, {String? promptId}) {
  return Drawing(
    id: id,
    title: '',
    imagePath: 'images/$id.jpg',
    thumbnailPath: null,
    isCompressed: false,
    createdAt: '2026-12-05T10:00:00',
    activityDate: '2026-12-05',
    durationMinutes: 0,
    category: null,
    notes: '',
    isFavorite: false,
    promptId: promptId,
  );
}

void main() {
  sqfliteFfiInit();

  group('built-in collection', () {
    test('has at least 10 prompts in every category', () {
      for (final String category in drawingCategoryIds) {
        final List<String>? texts = builtinPromptTexts[category];
        expect(texts, isNotNull, reason: category);
        expect(texts!.length, greaterThanOrEqualTo(10), reason: category);
      }
      expect(allBuiltinPrompts().length, greaterThanOrEqualTo(100));
    });

    test('only known categories, unique ids, no empty texts', () {
      final List<BuiltinPrompt> all = allBuiltinPrompts();
      expect(all.map((p) => p.id).toSet().length, all.length);
      for (final BuiltinPrompt p in all) {
        expect(drawingCategoryIds.contains(p.category), isTrue, reason: p.id);
        expect(p.text.trim().isNotEmpty, isTrue, reason: p.id);
      }
      expect(all.first.id, 'anatomy_01');
    });

    test('the example prompts from the plan are included', () {
      final Set<String> texts = allBuiltinPrompts().map((p) => p.text).toSet();
      expect(texts.contains('Draw a hand holding an object.'), isTrue);
      expect(texts.contains('Draw a chair in perspective.'), isTrue);
      expect(texts.contains('Do a 5-minute gesture drawing.'), isTrue);
      expect(texts.contains('Draw an object using only 20 lines.'), isTrue);
    });

    test('the daily pick is the same for the same date and salt', () {
      expect(pickPromptIndex('2026-12-05', 0, 100),
          pickPromptIndex('2026-12-05', 0, 100));
      expect(pickPromptIndex('2026-12-05', 0, 100),
          isNot(pickPromptIndex('2026-12-06', 0, 100)));
      expect(pickPromptIndex('2026-12-05', 3, 7), inInclusiveRange(0, 6));
    });
  });

  group('with a database', () {
    late Database db;
    late PromptRepository prompts;
    late DrawingRepository drawings;

    setUp(() async {
      db = await openTestDb();
      prompts = PromptRepository(() async => db);
      drawings = DrawingRepository(() async => db);
      await prompts.seedBuiltins();
    });

    tearDown(() async {
      await db.close();
    });

    test('seeding adds every prompt, and again changes nothing', () async {
      final int total = allBuiltinPrompts().length;
      expect(await prompts.countAll(), total);
      await prompts.seedBuiltins();
      expect(await prompts.countAll(), total);
    });

    test('seeding again keeps saved and completed states', () async {
      await prompts.setSaved('anatomy_01', true);
      await prompts.setCompleted('anatomy_02', true);
      await prompts.seedBuiltins();
      expect((await prompts.getById('anatomy_01'))!.status, PromptStatus.saved);
      expect((await prompts.getById('anatomy_02'))!.status, PromptStatus.completed);
    });

    test('today\'s prompt stays the same all day', () async {
      final Prompt a = (await prompts.getToday(today: '2026-12-05'))!;
      final Prompt b = (await prompts.getToday(today: '2026-12-05'))!;
      expect(b.id, a.id);
      expect(a.status, PromptStatus.fresh);
      expect(a.shownDate, '2026-12-05');
    });

    test('the next day gives another prompt', () async {
      final Prompt a = (await prompts.getToday(today: '2026-12-05'))!;
      final Prompt b = (await prompts.getToday(today: '2026-12-06'))!;
      expect(b.id, isNot(a.id));
    });

    test('skipping marks it skipped and gives another one', () async {
      final Prompt first = (await prompts.getToday(today: '2026-12-05'))!;
      final Prompt second = (await prompts.skipToday(today: '2026-12-05'))!;
      expect(second.id, isNot(first.id));
      expect((await prompts.getById(first.id))!.status, PromptStatus.skipped);
      // The new one is now today's prompt.
      expect((await prompts.getToday(today: '2026-12-05'))!.id, second.id);
    });

    test('saved prompts are not chosen as the prompt of the day', () async {
      await prompts.setSaved('anatomy_01', true);
      for (int day = 1; day <= 28; day++) {
        final String date = '2026-11-${day.toString().padLeft(2, '0')}';
        final Prompt p = (await prompts.getToday(today: date))!;
        expect(p.id, isNot('anatomy_01'), reason: date);
      }
    });

    test('save for later, remove, complete and undo', () async {
      await prompts.setSaved('portrait_01', true);
      expect((await prompts.getSaved()).map((p) => p.id), <String>['portrait_01']);

      await prompts.setSaved('portrait_01', false);
      expect(await prompts.getSaved(), isEmpty);
      expect((await prompts.getById('portrait_01'))!.status, PromptStatus.fresh);

      await prompts.setCompleted('portrait_01', true);
      final Prompt done = (await prompts.getById('portrait_01'))!;
      expect(done.isCompleted, isTrue);
      expect(done.completedAt, isNotNull);

      // A completed prompt cannot be saved for later.
      await prompts.setSaved('portrait_01', true);
      expect((await prompts.getById('portrait_01'))!.isCompleted, isTrue);

      await prompts.setCompleted('portrait_01', false);
      expect((await prompts.getById('portrait_01'))!.status, PromptStatus.fresh);
    });

    test('filters by category and by status', () async {
      await prompts.setSaved('animals_01', true);
      final List<Prompt> animals = await prompts.getAll(category: 'animals');
      expect(animals.every((p) => p.category == 'animals'), isTrue);
      expect(animals.length, builtinPromptTexts['animals']!.length);

      final List<Prompt> saved = await prompts.getAll(status: PromptStatus.saved);
      expect(saved.map((p) => p.id), <String>['animals_01']);
    });

    test('your own prompts: create, edit, delete', () async {
      final Prompt mine = await prompts.createCustom(
        text: '  Draw my grandmother\'s kitchen  ',
        category: 'imagination',
        notes: 'from memory',
      );
      expect(mine.isCustom, isTrue);
      expect(mine.id.startsWith('custom_'), isTrue);
      expect(mine.text, 'Draw my grandmother\'s kitchen');
      expect(mine.status, PromptStatus.fresh);

      await prompts.updateCustom(
        mine.id,
        text: 'Draw my grandmother\'s garden',
        category: 'still_life',
        notes: '',
      );
      final Prompt edited = (await prompts.getById(mine.id))!;
      expect(edited.text, 'Draw my grandmother\'s garden');
      expect(edited.category, 'still_life');

      await prompts.setCompleted(mine.id, true);
      expect((await prompts.getById(mine.id))!.isCompleted, isTrue);

      await prompts.deleteCustom(mine.id);
      expect(await prompts.getById(mine.id), isNull);
    });

    test('built-in prompts cannot be edited or deleted', () async {
      await expectLater(
        prompts.updateCustom('anatomy_01',
            text: 'x', category: 'anatomy', notes: ''),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        prompts.deleteCustom('anatomy_01'),
        throwsA(isA<StateError>()),
      );
      expect(await prompts.getById('anatomy_01'), isNotNull);
    });

    test('an empty custom prompt is refused', () async {
      await expectLater(
        prompts.createCustom(text: '   ', category: 'anatomy'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('drawings can be attached to a prompt', () async {
      await drawings.insertDrawing(makeDrawing('a'));
      await drawings.insertDrawing(makeDrawing('b'));

      await prompts.attachDrawings('anatomy_01', <String>['a', 'b']);
      expect(
        (await prompts.getAttachedDrawings('anatomy_01')).map((d) => d.id).toSet(),
        <String>{'a', 'b'},
      );

      await prompts.attachDrawings('anatomy_01', <String>['b']);
      expect(
        (await prompts.getAttachedDrawings('anatomy_01')).map((d) => d.id),
        <String>['b'],
      );
      expect((await drawings.getById('b'))!.promptId, 'anatomy_01');
      expect((await drawings.getById('a'))!.promptId, isNull);
    });

    test('deleting your prompt keeps the drawings made for it', () async {
      final Prompt mine = await prompts.createCustom(
        text: 'Draw a lighthouse',
        category: 'composition',
      );
      await drawings.insertDrawing(makeDrawing('keep', promptId: mine.id));

      await prompts.deleteCustom(mine.id);

      final Drawing? kept = await drawings.getById('keep');
      expect(kept, isNotNull);
      expect(kept!.promptId, isNull);
    });

    test('if today\'s custom prompt is deleted, another one is chosen', () async {
      final Prompt mine = await prompts.createCustom(
        text: 'Draw a lighthouse',
        category: 'composition',
      );
      // Make it today's prompt by choosing it directly.
      await db.insert(
        'app_settings',
        <String, Object?>{'key': 'daily_prompt_date', 'value': '2026-12-05'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await db.insert(
        'app_settings',
        <String, Object?>{'key': 'daily_prompt_id', 'value': mine.id},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      expect((await prompts.getToday(today: '2026-12-05'))!.id, mine.id);

      await prompts.deleteCustom(mine.id);
      final Prompt? replacement = await prompts.getToday(today: '2026-12-05');
      expect(replacement, isNotNull);
      expect(replacement!.id, isNot(mine.id));
    });

    test('when every prompt is used, the rotation starts again', () async {
      for (final BuiltinPrompt p in allBuiltinPrompts()) {
        await prompts.setCompleted(p.id, true);
      }
      final Prompt? today = await prompts.getToday(today: '2026-12-05');
      expect(today, isNotNull);
    });
  });
}
