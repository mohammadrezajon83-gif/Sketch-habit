import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:sketch_habit/services/image_storage_service.dart';

void main() {
  late Directory temp;
  late ImageStorageService storage;
  late File source;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('sketch_habit_test_');
    storage = ImageStorageService(
      rootProvider: () async => Directory(p.join(temp.path, 'root')),
      useIsolate: false,
    );
    source = File(p.join(temp.path, 'source.png'))
      ..writeAsBytesSync(img.encodePng(img.Image(width: 40, height: 20)));
  });

  tearDown(() {
    temp.deleteSync(recursive: true);
  });

  test('without options the original file is copied byte for byte', () async {
    final StoredImage stored =
        await storage.importImage(sourcePath: source.path, id: 'one');

    expect(stored.imagePath, 'images/one.png');
    expect(stored.thumbnailPath, 'thumbs/one.jpg');
    expect(stored.isCompressed, isFalse);
    expect(
      File(storage.resolve(stored.imagePath)).readAsBytesSync(),
      source.readAsBytesSync(),
    );
    expect(storage.exists(stored.thumbnailPath!), isTrue);
    expect(source.existsSync(), isTrue);
  });

  test('rotating swaps width and height', () async {
    final StoredImage stored = await storage.importImage(
      sourcePath: source.path,
      id: 'rot',
      rotationQuarterTurns: 1,
    );
    final img.Image? result = img.decodeImage(
      File(storage.resolve(stored.imagePath)).readAsBytesSync(),
    );
    expect(result, isNotNull);
    expect(result!.width, 20);
    expect(result.height, 40);
  });

  test('compression shrinks very large images', () async {
    final File big = File(p.join(temp.path, 'big.png'))
      ..writeAsBytesSync(img.encodePng(img.Image(width: 3000, height: 1000)));

    final StoredImage stored = await storage.importImage(
      sourcePath: big.path,
      id: 'big',
      compress: true,
    );
    final img.Image? result = img.decodeImage(
      File(storage.resolve(stored.imagePath)).readAsBytesSync(),
    );
    expect(stored.isCompressed, isTrue);
    expect(result!.width, 2048);
  });

  test('deleting removes only the given files', () async {
    final StoredImage a =
        await storage.importImage(sourcePath: source.path, id: 'a');
    final StoredImage b =
        await storage.importImage(sourcePath: source.path, id: 'b');

    await storage.deleteFiles(
      imagePath: a.imagePath,
      thumbnailPath: a.thumbnailPath,
    );

    expect(storage.exists(a.imagePath), isFalse);
    expect(storage.exists(a.thumbnailPath!), isFalse);
    expect(storage.exists(b.imagePath), isTrue);
    expect(storage.exists(b.thumbnailPath!), isTrue);
  });

  test('files outside the sketchbook folder are never deleted', () async {
    await storage.init();
    final File outside = File(p.join(temp.path, 'outside.txt'))
      ..writeAsStringSync('keep me');

    await storage.deleteFiles(imagePath: '../outside.txt');

    expect(outside.existsSync(), isTrue);
  });

  test('a broken image file is reported and leaves no files behind', () async {
    final File broken = File(p.join(temp.path, 'broken.jpg'))
      ..writeAsBytesSync(<int>[1, 2, 3, 4]);

    // Without edits the original is still kept, with no thumbnail.
    final StoredImage kept =
        await storage.importImage(sourcePath: broken.path, id: 'kept');
    expect(kept.thumbnailPath, isNull);
    expect(storage.exists(kept.imagePath), isTrue);

    // With rotation the edit fails, and nothing is left behind.
    await expectLater(
      storage.importImage(
        sourcePath: broken.path,
        id: 'bad',
        rotationQuarterTurns: 1,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(storage.exists('images/bad.jpg'), isFalse);
  });
}
