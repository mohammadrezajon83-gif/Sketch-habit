import '../data/repositories/drawing_repository.dart';
import 'image_storage_service.dart';

/// Quiet housekeeping when the app starts.
///
/// Removes photo files that no drawing uses (left behind when a photo import
/// was interrupted). It is careful: nothing is removed if the drawing list
/// cannot be read or is empty, and recent files are never touched.
Future<int> removeLeftoverImageFiles({
  required DatabaseProvider dbProvider,
  required ImageStorageService storage,
}) async {
  try {
    final db = await dbProvider();
    final rows = await db.query(
      'drawings',
      columns: <String>['image_path', 'thumbnail_path'],
    );
    if (rows.isEmpty) return 0;
    final Set<String> used = <String>{};
    for (final Map<String, Object?> r in rows) {
      for (final String key in <String>['image_path', 'thumbnail_path']) {
        final Object? v = r[key];
        if (v is String && v.isNotEmpty) used.add(v);
      }
    }
    return await storage.removeUnusedFiles(used);
  } catch (_) {
    return 0;
  }
}
