import 'package:flutter/foundation.dart';

import '../core/utils/id_utils.dart';
import '../data/repositories/drawing_repository.dart';
import '../domain/models/drawing.dart';
import '../services/image_storage_service.dart';

/// Holds the gallery list (one page at a time) and the add/edit/delete actions.
class DrawingsController extends ChangeNotifier {
  DrawingsController({
    required this.repository,
    required this.storage,
    required this.onDataChanged,
    this.enabled = true,
  });

  final DrawingRepository repository;
  final ImageStorageService storage;

  /// Called after every add/edit/delete, to recalculate the streak.
  final Future<void> Function() onDataChanged;

  /// Tests turn this off, because the real database needs a phone.
  final bool enabled;

  static const int pageSize = 60;

  final List<Drawing> _items = <Drawing>[];
  DrawingFilter _filter = const DrawingFilter();
  List<String> _tags = <String>[];
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _gridView = true;
  String? _error;
  int _loadToken = 0;
  int _revision = 0;
  bool _disposed = false;

  List<Drawing> get items => List<Drawing>.unmodifiable(_items);
  DrawingFilter get filter => _filter;
  List<String> get tags => _tags;
  bool get loading => _loading;
  bool get hasMore => _hasMore;
  bool get isGridView => _gridView;
  String? get error => _error;

  /// Goes up after every successful reload. Screens use it to refresh.
  int get revision => _revision;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Loads the first page again (after a filter change or any data change).
  Future<void> reload() async {
    if (!enabled) return;
    final int token = ++_loadToken;
    _loading = true;
    _error = null;
    _notify();
    try {
      await storage.init();
      final List<Drawing> page = await repository.getPage(
        filter: _filter,
        limit: pageSize,
        offset: 0,
      );
      final List<String> tags = await repository.topTags();
      if (token != _loadToken) return;
      _items
        ..clear()
        ..addAll(page);
      _hasMore = page.length == pageSize;
      _tags = tags;
      _revision += 1;
    } catch (e) {
      if (token != _loadToken) return;
      _error = e.toString();
    }
    _loading = false;
    _notify();
  }

  /// Loads the next page (called while scrolling).
  Future<void> loadMore() async {
    if (!enabled || _loading || _loadingMore || !_hasMore) return;
    final int token = _loadToken;
    _loadingMore = true;
    try {
      final List<Drawing> page = await repository.getPage(
        filter: _filter,
        limit: pageSize,
        offset: _items.length,
      );
      if (token != _loadToken) {
        _loadingMore = false;
        return;
      }
      _items.addAll(page);
      _hasMore = page.length == pageSize;
    } catch (e) {
      _error = e.toString();
      _hasMore = false;
    }
    _loadingMore = false;
    _notify();
  }

  void setSearch(String text) {
    if (text == _filter.search) return;
    _filter = _filter.withSearch(text);
    reload();
  }

  void setCategory(String? category) {
    _filter = _filter.withCategory(category);
    reload();
  }

  void setTag(String? tag) {
    _filter = _filter.withTag(tag);
    reload();
  }

  void setFavoritesOnly(bool value) {
    _filter = _filter.withFavoritesOnly(value);
    reload();
  }

  void toggleSort() {
    _filter = _filter.withNewestFirst(!_filter.newestFirst);
    reload();
  }

  void toggleView() {
    _gridView = !_gridView;
    _notify();
  }

  /// Saves a new drawing: files first, then the database. If the database
  /// step fails, the new files are removed again.
  Future<Drawing> addDrawing({
    required String sourcePath,
    required DrawingDraft draft,
    int rotationQuarterTurns = 0,
    bool compress = false,
  }) async {
    final String id = generateId();
    final StoredImage stored = await storage.importImage(
      sourcePath: sourcePath,
      id: id,
      rotationQuarterTurns: rotationQuarterTurns,
      compress: compress,
    );

    final Drawing drawing = Drawing(
      id: id,
      title: draft.title,
      imagePath: stored.imagePath,
      thumbnailPath: stored.thumbnailPath,
      isCompressed: stored.isCompressed,
      createdAt: DateTime.now().toIso8601String(),
      activityDate: draft.activityDate,
      durationMinutes: draft.durationMinutes,
      category: draft.category,
      notes: draft.notes,
      isFavorite: draft.isFavorite,
      tags: draft.tags,
      skills: draft.skills,
      sessionId: draft.sessionId,
      promptId: draft.promptId,
    );

    try {
      await repository.insertDrawing(drawing);
    } catch (e) {
      await storage.deleteFiles(
        imagePath: stored.imagePath,
        thumbnailPath: stored.thumbnailPath,
      );
      rethrow;
    }

    await onDataChanged();
    await reload();
    return drawing;
  }

  Future<void> updateDrawing(Drawing drawing) async {
    await repository.updateDrawing(drawing);
    await onDataChanged();
    await reload();
  }

  Future<void> deleteDrawing(String id) async {
    final Drawing? removed = await repository.deleteDrawing(id);
    if (removed != null) {
      await storage.deleteFiles(
        imagePath: removed.imagePath,
        thumbnailPath: removed.thumbnailPath,
      );
    }
    await onDataChanged();
    await reload();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
