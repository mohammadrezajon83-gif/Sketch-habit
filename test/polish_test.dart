import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sketch_habit/services/image_storage_service.dart';
import 'package:sketch_habit/state/theme_controller.dart';

void main() {
  group('theme is remembered', () {
    test('text to theme', () {
      expect(themeModeFromText('light'), ThemeMode.light);
      expect(themeModeFromText('dark'), ThemeMode.dark);
      expect(themeModeFromText('system'), ThemeMode.system);
      expect(themeModeFromText(null), ThemeMode.system);
      expect(themeModeFromText('nonsense'), ThemeMode.system);
    });

    test('the user\'s change is reported so it can be saved', () {
      final List<ThemeMode> saved = <ThemeMode>[];
      final ThemeController c = ThemeController(
        onChanged: (ThemeMode m) async => saved.add(m),
      );
      c.setMode(ThemeMode.dark);
      c.setMode(ThemeMode.dark);
      c.setMode(ThemeMode.light);
      expect(saved, <ThemeMode>[ThemeMode.dark, ThemeMode.light]);
    });

    test('restoring a saved theme does not save it again', () {
      final List<ThemeMode> saved = <ThemeMode>[];
      final ThemeController c = ThemeController(
        onChanged: (ThemeMode m) async => saved.add(m),
      );
      c.restore(ThemeMode.dark);
      expect(c.mode, ThemeMode.dark);
      expect(saved, isEmpty);
    });
  });

  group('leftover photo files', () {
    late Directory temp;
    late ImageStorageService storage;

    setUp(() async {
      temp = Directory.systemTemp.createTempSync('leftover_');
      storage = ImageStorageService(
        rootProvider: () async => Directory(p.join(temp.path, 'root')),
        useIsolate: false,
      );
      await storage.init();
    });

    tearDown(() => temp.deleteSync(recursive: true));

    File make(String rel, {bool old = true}) {
      final File f = File(p.join(temp.path, 'root', rel))..writeAsBytesSync(<int>[1, 2, 3]);
      if (old) f.setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
      return f;
    }

    test('old unused files and half-written files are removed', () async {
      final File used = make('images/used.jpg');
      final File usedThumb = make('thumbs/used.jpg');
      final File unused = make('images/unused.jpg');
      final File part = make('images/half.jpg.part');
      final File tmp = make('thumbs/x.tmp');

      final int removed = await storage.removeUnusedFiles(
        <String>{'images/used.jpg', 'thumbs/used.jpg'},
      );

      expect(removed, 3);
      expect(used.existsSync(), isTrue);
      expect(usedThumb.existsSync(), isTrue);
      expect(unused.existsSync(), isFalse);
      expect(part.existsSync(), isFalse);
      expect(tmp.existsSync(), isFalse);
    });

    test('a recent file (maybe being imported right now) is never removed', () async {
      final File fresh = make('images/fresh.jpg', old: false);
      final int removed = await storage.removeUnusedFiles(<String>{});
      expect(removed, 0);
      expect(fresh.existsSync(), isTrue);
    });
  });
}
