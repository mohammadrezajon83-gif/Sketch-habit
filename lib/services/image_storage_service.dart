import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class StoredImage {
  const StoredImage({
    required this.imagePath,
    required this.thumbnailPath,
    required this.isCompressed,
  });

  /// Relative to the sketchbook folder, e.g. "images/abc.jpg".
  final String imagePath;

  /// Null when a thumbnail could not be made (the full image is used then).
  final String? thumbnailPath;

  final bool isCompressed;
}

class ProcessRequest {
  const ProcessRequest({
    required this.sourcePath,
    required this.imageDestPath,
    required this.thumbDestPath,
    required this.rotationQuarterTurns,
    required this.compress,
    required this.reencode,
  });

  final String sourcePath;
  final String imageDestPath;
  final String thumbDestPath;
  final int rotationQuarterTurns;
  final bool compress;
  final bool reencode;
}

/// Copies/processes one image. Runs in a background isolate.
/// Returns true when a thumbnail was created.
bool processImage(ProcessRequest r) {
  final Uint8List bytes = File(r.sourcePath).readAsBytesSync();

  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    decoded = null;
  }

  if (decoded == null) {
    if (r.reencode) {
      throw const FormatException('This image format cannot be edited.');
    }
    // Keep the original untouched, even if we cannot make a thumbnail.
    _writeAtomically(r.imageDestPath, bytes);
    return false;
  }

  img.Image working = img.bakeOrientation(decoded);

  final int turns = r.rotationQuarterTurns % 4;
  if (turns != 0) {
    working = img.copyRotate(working, angle: 90.0 * turns);
  }

  if (r.compress) {
    const int maxSide = 2048;
    if (working.width >= working.height && working.width > maxSide) {
      working = img.copyResize(working, width: maxSide);
    } else if (working.height > working.width && working.height > maxSide) {
      working = img.copyResize(working, height: maxSide);
    }
  }

  if (r.reencode) {
    final Uint8List jpg = img.encodeJpg(working, quality: r.compress ? 80 : 95);
    _writeAtomically(r.imageDestPath, jpg);
  } else {
    _writeAtomically(r.imageDestPath, bytes);
  }

  try {
    const int thumbSide = 360;
    img.Image thumb = working;
    if (working.width >= working.height && working.width > thumbSide) {
      thumb = img.copyResize(working, width: thumbSide);
    } else if (working.height > working.width && working.height > thumbSide) {
      thumb = img.copyResize(working, height: thumbSide);
    }
    _writeAtomically(r.thumbDestPath, img.encodeJpg(thumb, quality: 80));
    return true;
  } catch (_) {
    return false;
  }
}

/// Writes to a temporary file first, then renames. An interrupted import
/// can therefore never leave a half-written image behind.
void _writeAtomically(String destPath, List<int> data) {
  final File temp = File('$destPath.tmp');
  try {
    temp.writeAsBytesSync(data, flush: true);
    temp.renameSync(destPath);
  } catch (_) {
    try {
      if (temp.existsSync()) temp.deleteSync();
    } catch (_) {}
    rethrow;
  }
}

/// Keeps drawing images and thumbnails inside one private app folder.
class ImageStorageService {
  ImageStorageService({
    Future<Directory> Function()? rootProvider,
    this.useIsolate = true,
  }) : _rootProvider = rootProvider ?? _defaultRoot;

  final Future<Directory> Function() _rootProvider;

  /// Tests set this to false.
  final bool useIsolate;

  String? _rootPath;

  static Future<Directory> _defaultRoot() async {
    final Directory docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'sketchbook'));
  }

  Future<void> init() async {
    if (_rootPath != null) return;
    final Directory root = await _rootProvider();
    await Directory(p.join(root.path, 'images')).create(recursive: true);
    await Directory(p.join(root.path, 'thumbs')).create(recursive: true);
    _rootPath = root.path;
  }

  /// The sketchbook folder on the phone.
  Future<String> rootDirectoryPath() async {
    await init();
    return _rootPath!;
  }

  /// Deletes files that no drawing uses: leftovers of an interrupted photo
  /// import. Only files older than [minAge] are touched, so a photo that is
  /// being imported right now is never removed. Returns how many were deleted.
  Future<int> removeUnusedFiles(
    Set<String> usedRelativePaths, {
    Duration minAge = const Duration(hours: 1),
  }) async {
    await init();
    final String root = _rootPath!;
    final DateTime limit = DateTime.now().subtract(minAge);
    int removed = 0;
    for (final String folder in <String>['images', 'thumbs']) {
      final Directory dir = Directory(p.join(root, folder));
      if (!await dir.exists()) continue;
      await for (final FileSystemEntity entity in dir.list()) {
        if (entity is! File) continue;
        final String name = p.basename(entity.path);
        final bool leftover = name.endsWith('.part') || name.endsWith('.tmp');
        if (!leftover && usedRelativePaths.contains('$folder/$name')) continue;
        try {
          if ((await entity.lastModified()).isAfter(limit)) continue;
          await entity.delete();
          removed += 1;
        } catch (_) {}
      }
    }
    return removed;
  }

  /// Full path of a stored image. Call init() once before using this.
  String resolve(String relativePath) {
    final String? root = _rootPath;
    if (root == null) return relativePath;
    return p.normalize(p.join(root, relativePath));
  }

  bool exists(String relativePath) => File(resolve(relativePath)).existsSync();

  /// Saves a picked photo into the sketchbook.
  ///
  /// With no rotation and no compression the ORIGINAL file is copied
  /// byte for byte, so full quality is kept.
  Future<StoredImage> importImage({
    required String sourcePath,
    required String id,
    int rotationQuarterTurns = 0,
    bool compress = false,
  }) async {
    await init();
    final String root = _rootPath!;

    final bool reencode = compress || rotationQuarterTurns % 4 != 0;
    final String ext = reencode ? 'jpg' : _safeExtension(sourcePath);
    final String imageRel = 'images/$id.$ext';
    final String thumbRel = 'thumbs/$id.jpg';

    final ProcessRequest request = ProcessRequest(
      sourcePath: sourcePath,
      imageDestPath: p.join(root, imageRel),
      thumbDestPath: p.join(root, thumbRel),
      rotationQuarterTurns: rotationQuarterTurns,
      compress: compress,
      reencode: reencode,
    );

    bool thumbCreated;
    try {
      if (useIsolate) {
        thumbCreated = await compute(processImage, request);
      } else {
        thumbCreated = processImage(request);
      }
    } catch (e) {
      await deleteFiles(imagePath: imageRel, thumbnailPath: thumbRel);
      rethrow;
    }

    return StoredImage(
      imagePath: imageRel,
      thumbnailPath: thumbCreated ? thumbRel : null,
      isCompressed: compress,
    );
  }

  /// Deletes exactly the given files, and only if they are inside the
  /// sketchbook folder. Never throws.
  Future<void> deleteFiles({String? imagePath, String? thumbnailPath}) async {
    await init();
    final String root = _rootPath!;
    final List<String?> targets = <String?>[imagePath, thumbnailPath];
    for (final String? relative in targets) {
      if (relative == null || relative.isEmpty) continue;
      final String full = p.normalize(p.join(root, relative));
      if (!p.isWithin(root, full)) continue;
      try {
        final File file = File(full);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
  }

  String _safeExtension(String path) {
    const Set<String> allowed = <String>{
      'jpg',
      'jpeg',
      'png',
      'webp',
      'gif',
      'bmp',
      'heic',
      'heif',
    };
    final String ext = p.extension(path).toLowerCase().replaceFirst('.', '');
    return allowed.contains(ext) ? ext : 'jpg';
  }
}
