import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sketch_habit/services/zip_io.dart';

void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('zip_test_'));
  tearDown(() => temp.deleteSync(recursive: true));

  test('CRC-32 of the standard test text', () {
    expect(crc32Update(0, '123456789'.codeUnits), 0xCBF43926);
  });

  test('CRC-32 can be calculated piece by piece', () {
    final int whole = crc32Update(0, '123456789'.codeUnits);
    final int parts = crc32Update(crc32Update(0, '1234'.codeUnits), '56789'.codeUnits);
    expect(parts, whole);
  });

  test('files written can be read back exactly', () async {
    final File big = File(p.join(temp.path, 'big.bin'))
      ..writeAsBytesSync(List<int>.generate(300000, (int i) => i % 251));
    final File out = File(p.join(temp.path, 'a.zip'));

    final ZipWriter w = await ZipWriter.create(out);
    await w.addBytes('hello.txt', 'Hello, ZIP!'.codeUnits);
    await w.addFile('images/big.bin', big);
    await w.addBytes('empty.txt', <int>[]);
    await w.close();

    final ZipReader r = await ZipReader.open(out);
    expect(r.entries.map((e) => e.name).toList(),
        <String>['hello.txt', 'images/big.bin', 'empty.txt']);
    expect(String.fromCharCodes(await r.readBytes(r.find('hello.txt')!)), 'Hello, ZIP!');
    expect((await r.readBytes(r.find('empty.txt')!)).length, 0);

    final File back = File(p.join(temp.path, 'back.bin'));
    await r.extractTo(r.find('images/big.bin')!, back);
    expect(back.readAsBytesSync(), big.readAsBytesSync());
  });

  test('names with other letters work', () async {
    final File out = File(p.join(temp.path, 'n.zip'));
    final ZipWriter w = await ZipWriter.create(out);
    await w.addBytes('images/caf\u00e9.txt', 'x'.codeUnits);
    await w.close();
    final ZipReader r = await ZipReader.open(out);
    expect(r.entries.single.name, 'images/caf\u00e9.txt');
  });

  test('a damaged file is noticed', () async {
    final File out = File(p.join(temp.path, 'd.zip'));
    final ZipWriter w = await ZipWriter.create(out);
    await w.addBytes('data.bin', List<int>.generate(1000, (int i) => i % 200));
    await w.close();

    final Uint8List bytes = out.readAsBytesSync();
    bytes[100] = bytes[100] ^ 0xFF;
    out.writeAsBytesSync(bytes);

    final ZipReader r = await ZipReader.open(out);
    await expectLater(r.readBytes(r.entries.single), throwsA(isA<ZipException>()));
    await expectLater(
      r.extractTo(r.entries.single, File(p.join(temp.path, 'x'))),
      throwsA(isA<ZipException>()),
    );
  });

  test('something that is not a ZIP is refused', () async {
    final File f = File(p.join(temp.path, 'no.zip'))
      ..writeAsBytesSync(List<int>.filled(100, 7));
    await expectLater(ZipReader.open(f), throwsA(isA<ZipException>()));
    await expectLater(
      ZipReader.open(File(p.join(temp.path, 'missing.zip'))),
      throwsA(isA<ZipException>()),
    );
  });

  test('unsafe names are rejected', () {
    expect(isSafeEntryName('images/a.jpg'), isTrue);
    expect(isSafeEntryName('backup.json'), isTrue);
    expect(isSafeEntryName('../evil.txt'), isFalse);
    expect(isSafeEntryName('images/../../evil.txt'), isFalse);
    expect(isSafeEntryName('/etc/passwd'), isFalse);
    expect(isSafeEntryName('C:/x'), isFalse);
    expect(isSafeEntryName('a\\b'), isFalse);
    expect(isSafeEntryName(''), isFalse);
  });
}
