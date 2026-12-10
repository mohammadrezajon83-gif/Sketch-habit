import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class ZipException implements Exception {
  const ZipException(this.message);

  final String message;

  @override
  String toString() => message;
}

final List<int> _crcTable = () {
  final List<int> table = List<int>.filled(256, 0);
  for (int n = 0; n < 256; n++) {
    int c = n;
    for (int k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1);
    }
    table[n] = c;
  }
  return table;
}();

/// CRC-32 of [data], continuing from [crc] (start with 0).
int crc32Update(int crc, List<int> data) {
  int c = crc ^ 0xFFFFFFFF;
  for (int i = 0; i < data.length; i++) {
    c = _crcTable[(c ^ data[i]) & 0xFF] ^ (c >> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

/// Only plain relative names are accepted when reading a ZIP.
bool isSafeEntryName(String name) {
  if (name.isEmpty || name.startsWith('/') || name.startsWith('\\')) return false;
  if (name.contains(':') || name.contains('\\')) return false;
  for (final String part in name.split('/')) {
    if (part == '..') return false;
  }
  return true;
}

const int _chunk = 65536;

class _Written {
  _Written(this.name, this.crc, this.size, this.offset);

  final String name;
  final int crc;
  final int size;
  final int offset;
}

/// Writes a ZIP file one file at a time (nothing is held in memory).
/// Files are stored without extra compression, because photos are already
/// compressed.
class ZipWriter {
  ZipWriter._(this._raf);

  final RandomAccessFile _raf;
  int _offset = 0;
  final List<_Written> _entries = <_Written>[];

  static Future<ZipWriter> create(File file) async {
    return ZipWriter._(await file.open(mode: FileMode.write));
  }

  int get entryCount => _entries.length;

  Future<void> addBytes(String name, List<int> bytes) async {
    final int crc = crc32Update(0, bytes);
    await _writeEntry(name, crc, bytes.length, (RandomAccessFile out) async {
      await out.writeFrom(bytes);
    });
  }

  Future<void> addFile(String name, File file) async {
    final RandomAccessFile reader = await file.open();
    try {
      int crc = 0;
      int size = 0;
      while (true) {
        final Uint8List chunk = await reader.read(_chunk);
        if (chunk.isEmpty) break;
        crc = crc32Update(crc, chunk);
        size += chunk.length;
      }
      await _writeEntry(name, crc, size, (RandomAccessFile out) async {
        await reader.setPosition(0);
        int remaining = size;
        while (remaining > 0) {
          final Uint8List chunk =
              await reader.read(remaining < _chunk ? remaining : _chunk);
          if (chunk.isEmpty) {
            throw ZipException('A file changed while it was being saved: $name');
          }
          await out.writeFrom(chunk);
          remaining -= chunk.length;
        }
      });
    } finally {
      await reader.close();
    }
  }

  (int, int) _dosNow() {
    final DateTime n = DateTime.now();
    final int year = n.year < 1980 ? 1980 : n.year;
    final int time = (n.hour << 11) | (n.minute << 5) | (n.second ~/ 2);
    final int date = ((year - 1980) << 9) | (n.month << 5) | n.day;
    return (time, date);
  }

  Future<void> _writeEntry(
    String name,
    int crc,
    int size,
    Future<void> Function(RandomAccessFile) writeData,
  ) async {
    if (size > 0xFFFFFFF0 || _offset > 0xFFFFFFF0) {
      throw const ZipException('This backup is too large for one ZIP file.');
    }
    if (_entries.length >= 65000) {
      throw const ZipException('Too many files for one ZIP file.');
    }
    final Uint8List nameBytes = Uint8List.fromList(utf8.encode(name));
    final (int time, int date) = _dosNow();
    final ByteData h = ByteData(30);
    h.setUint32(0, 0x04034b50, Endian.little);
    h.setUint16(4, 20, Endian.little);
    h.setUint16(6, 0x0800, Endian.little); // UTF-8 names
    h.setUint16(8, 0, Endian.little); // stored
    h.setUint16(10, time, Endian.little);
    h.setUint16(12, date, Endian.little);
    h.setUint32(14, crc, Endian.little);
    h.setUint32(18, size, Endian.little);
    h.setUint32(22, size, Endian.little);
    h.setUint16(26, nameBytes.length, Endian.little);
    h.setUint16(28, 0, Endian.little);

    final int start = _offset;
    await _raf.writeFrom(h.buffer.asUint8List());
    await _raf.writeFrom(nameBytes);
    await writeData(_raf);
    _offset += 30 + nameBytes.length + size;
    _entries.add(_Written(name, crc, size, start));
  }

  /// Writes the file list and closes the file.
  Future<void> close() async {
    try {
      final (int time, int date) = _dosNow();
      final int cdStart = _offset;
      int cdSize = 0;
      for (final _Written e in _entries) {
        final Uint8List nameBytes = Uint8List.fromList(utf8.encode(e.name));
        final ByteData c = ByteData(46);
        c.setUint32(0, 0x02014b50, Endian.little);
        c.setUint16(4, 20, Endian.little);
        c.setUint16(6, 20, Endian.little);
        c.setUint16(8, 0x0800, Endian.little);
        c.setUint16(10, 0, Endian.little);
        c.setUint16(12, time, Endian.little);
        c.setUint16(14, date, Endian.little);
        c.setUint32(16, e.crc, Endian.little);
        c.setUint32(20, e.size, Endian.little);
        c.setUint32(24, e.size, Endian.little);
        c.setUint16(28, nameBytes.length, Endian.little);
        c.setUint32(42, e.offset, Endian.little);
        await _raf.writeFrom(c.buffer.asUint8List());
        await _raf.writeFrom(nameBytes);
        cdSize += 46 + nameBytes.length;
      }
      final ByteData end = ByteData(22);
      end.setUint32(0, 0x06054b50, Endian.little);
      end.setUint16(8, _entries.length, Endian.little);
      end.setUint16(10, _entries.length, Endian.little);
      end.setUint32(12, cdSize, Endian.little);
      end.setUint32(16, cdStart, Endian.little);
      await _raf.writeFrom(end.buffer.asUint8List());
      await _raf.flush();
    } finally {
      await _raf.close();
    }
  }
}

class ZipEntryInfo {
  const ZipEntryInfo({
    required this.name,
    required this.method,
    required this.crc,
    required this.compressedSize,
    required this.size,
    required this.localOffset,
  });

  final String name;
  final int method;
  final int crc;
  final int compressedSize;
  final int size;
  final int localOffset;

  bool get isDirectory => name.endsWith('/');
}

/// Reads a ZIP file. Every file is checked with its CRC-32, so a damaged
/// backup is noticed instead of being restored.
class ZipReader {
  ZipReader._(this._file, this.entries);

  final File _file;
  final List<ZipEntryInfo> entries;

  static Future<ZipReader> open(File file) async {
    if (!await file.exists()) {
      throw const ZipException('The file was not found.');
    }
    final int length = await file.length();
    if (length < 22) throw const ZipException('This is not a ZIP file.');
    final RandomAccessFile raf = await file.open();
    try {
      final int tail = length < 65557 ? length : 65557;
      await raf.setPosition(length - tail);
      final Uint8List buf = await raf.read(tail);
      int eocd = -1;
      for (int i = buf.length - 22; i >= 0; i--) {
        if (buf[i] == 0x50 &&
            buf[i + 1] == 0x4b &&
            buf[i + 2] == 0x05 &&
            buf[i + 3] == 0x06) {
          eocd = i;
          break;
        }
      }
      if (eocd < 0) throw const ZipException('This is not a ZIP file.');
      final ByteData bd = ByteData.sublistView(buf);
      final int total = bd.getUint16(eocd + 10, Endian.little);
      final int cdSize = bd.getUint32(eocd + 12, Endian.little);
      final int cdOffset = bd.getUint32(eocd + 16, Endian.little);
      if (total == 0xFFFF || cdOffset == 0xFFFFFFFF) {
        throw const ZipException('This ZIP file type is not supported.');
      }
      if (cdOffset + cdSize > length) {
        throw const ZipException('This ZIP file is damaged.');
      }
      await raf.setPosition(cdOffset);
      final Uint8List cd = await raf.read(cdSize);
      final ByteData c = ByteData.sublistView(cd);
      final List<ZipEntryInfo> entries = <ZipEntryInfo>[];
      int pos = 0;
      for (int i = 0; i < total; i++) {
        if (pos + 46 > cd.length || c.getUint32(pos, Endian.little) != 0x02014b50) {
          throw const ZipException('This ZIP file is damaged.');
        }
        final int method = c.getUint16(pos + 10, Endian.little);
        final int crc = c.getUint32(pos + 16, Endian.little);
        final int compressed = c.getUint32(pos + 20, Endian.little);
        final int size = c.getUint32(pos + 24, Endian.little);
        final int nameLen = c.getUint16(pos + 28, Endian.little);
        final int extraLen = c.getUint16(pos + 30, Endian.little);
        final int commentLen = c.getUint16(pos + 32, Endian.little);
        final int offset = c.getUint32(pos + 42, Endian.little);
        final String name = utf8.decode(
          cd.sublist(pos + 46, pos + 46 + nameLen),
          allowMalformed: true,
        );
        entries.add(
          ZipEntryInfo(
            name: name,
            method: method,
            crc: crc,
            compressedSize: compressed,
            size: size,
            localOffset: offset,
          ),
        );
        pos += 46 + nameLen + extraLen + commentLen;
      }
      return ZipReader._(file, entries);
    } finally {
      await raf.close();
    }
  }

  ZipEntryInfo? find(String name) {
    for (final ZipEntryInfo e in entries) {
      if (e.name == name) return e;
    }
    return null;
  }

  Future<int> _dataStart(RandomAccessFile raf, ZipEntryInfo e) async {
    await raf.setPosition(e.localOffset);
    final Uint8List head = await raf.read(30);
    if (head.length < 30) throw const ZipException('This ZIP file is damaged.');
    final ByteData h = ByteData.sublistView(head);
    if (h.getUint32(0, Endian.little) != 0x04034b50) {
      throw const ZipException('This ZIP file is damaged.');
    }
    return e.localOffset + 30 + h.getUint16(26, Endian.little) + h.getUint16(28, Endian.little);
  }

  void _checkMethod(ZipEntryInfo e) {
    if (e.method != 0 && e.method != 8) {
      throw ZipException('Unsupported compression for ${e.name}.');
    }
  }

  /// A whole file in memory (use for small files such as the JSON).
  Future<Uint8List> readBytes(ZipEntryInfo e) async {
    _checkMethod(e);
    final RandomAccessFile raf = await _file.open();
    try {
      await raf.setPosition(await _dataStart(raf, e));
      final Uint8List data = await raf.read(e.compressedSize);
      if (data.length != e.compressedSize) {
        throw const ZipException('This ZIP file is damaged.');
      }
      final Uint8List result = e.method == 8
          ? Uint8List.fromList(ZLibCodec(raw: true).decode(data))
          : data;
      if (result.length != e.size || crc32Update(0, result) != e.crc) {
        throw ZipException('The file ${e.name} is damaged.');
      }
      return result;
    } finally {
      await raf.close();
    }
  }

  /// Writes one file out. Stored files are copied piece by piece.
  Future<void> extractTo(ZipEntryInfo e, File out) async {
    _checkMethod(e);
    if (e.method == 8) {
      await out.writeAsBytes(await readBytes(e), flush: true);
      return;
    }
    final RandomAccessFile raf = await _file.open();
    final RandomAccessFile sink = await out.open(mode: FileMode.write);
    try {
      await raf.setPosition(await _dataStart(raf, e));
      int remaining = e.compressedSize;
      int crc = 0;
      while (remaining > 0) {
        final Uint8List chunk =
            await raf.read(remaining < _chunk ? remaining : _chunk);
        if (chunk.isEmpty) throw const ZipException('This ZIP file is damaged.');
        crc = crc32Update(crc, chunk);
        await sink.writeFrom(chunk);
        remaining -= chunk.length;
      }
      if (crc != e.crc) throw ZipException('The file ${e.name} is damaged.');
    } finally {
      await raf.close();
      await sink.close();
    }
  }
}
