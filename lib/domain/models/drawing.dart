/// One drawing in the sketchbook.
///
/// [imagePath] and [thumbnailPath] are RELATIVE to the sketchbook folder
/// (for example "images/abc.jpg"), so backups keep working on any phone.
class Drawing {
  const Drawing({
    required this.id,
    required this.title,
    required this.imagePath,
    required this.thumbnailPath,
    required this.isCompressed,
    required this.createdAt,
    required this.activityDate,
    required this.durationMinutes,
    required this.category,
    required this.notes,
    required this.isFavorite,
    this.tags = const <String>[],
    this.skills = const <String>[],
    this.sessionId,
    this.promptId,
  });

  final String id;
  final String title;
  final String imagePath;
  final String? thumbnailPath;
  final bool isCompressed;
  final String createdAt;
  final String activityDate;
  final int durationMinutes;
  final String? category;
  final String notes;
  final bool isFavorite;
  final List<String> tags;
  final List<String> skills;

  /// The timer session this drawing belongs to (if any).
  final String? sessionId;

  /// The drawing prompt this drawing answers (if any).
  final String? promptId;

  factory Drawing.fromRow(
    Map<String, Object?> row, {
    List<String> tags = const <String>[],
    List<String> skills = const <String>[],
  }) {
    return Drawing(
      id: row['id'] as String,
      title: (row['title'] as String?) ?? '',
      imagePath: row['image_path'] as String,
      thumbnailPath: row['thumbnail_path'] as String?,
      isCompressed: ((row['is_compressed'] as int?) ?? 0) == 1,
      createdAt: row['created_at'] as String,
      activityDate: row['activity_date'] as String,
      durationMinutes: (row['duration_minutes'] as int?) ?? 0,
      category: row['category'] as String?,
      notes: (row['notes'] as String?) ?? '',
      isFavorite: ((row['is_favorite'] as int?) ?? 0) == 1,
      tags: tags,
      skills: skills,
      sessionId: row['session_id'] as String?,
      promptId: row['prompt_id'] as String?,
    );
  }

  Map<String, Object?> toRow() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'image_path': imagePath,
      'thumbnail_path': thumbnailPath,
      'is_compressed': isCompressed ? 1 : 0,
      'created_at': createdAt,
      'activity_date': activityDate,
      'duration_minutes': durationMinutes,
      'category': category,
      'notes': notes,
      'is_favorite': isFavorite ? 1 : 0,
      'session_id': sessionId,
      'prompt_id': promptId,
    };
  }

  Drawing copyWith({
    String? title,
    String? notes,
    String? category,
    bool clearCategory = false,
    int? durationMinutes,
    String? activityDate,
    bool? isFavorite,
    List<String>? tags,
    List<String>? skills,
  }) {
    return Drawing(
      id: id,
      title: title ?? this.title,
      imagePath: imagePath,
      thumbnailPath: thumbnailPath,
      isCompressed: isCompressed,
      createdAt: createdAt,
      activityDate: activityDate ?? this.activityDate,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      category: clearCategory ? null : (category ?? this.category),
      notes: notes ?? this.notes,
      isFavorite: isFavorite ?? this.isFavorite,
      tags: tags ?? this.tags,
      skills: skills ?? this.skills,
      sessionId: sessionId,
      promptId: promptId,
    );
  }
}

/// What the user types when adding a new drawing.
class DrawingDraft {
  const DrawingDraft({
    required this.activityDate,
    this.title = '',
    this.notes = '',
    this.category,
    this.tags = const <String>[],
    this.skills = const <String>[],
    this.durationMinutes = 0,
    this.isFavorite = false,
    this.sessionId,
    this.promptId,
  });

  final String activityDate;
  final String title;
  final String notes;
  final String? category;
  final List<String> tags;
  final List<String> skills;
  final int durationMinutes;
  final bool isFavorite;
  final String? sessionId;
  final String? promptId;
}

/// Search and filter settings for the gallery.
class DrawingFilter {
  const DrawingFilter({
    this.category,
    this.tag,
    this.favoritesOnly = false,
    this.search = '',
    this.newestFirst = true,
    this.activityDate,
  });

  final String? category;
  final String? tag;
  final bool favoritesOnly;
  final String search;
  final bool newestFirst;
  final String? activityDate;

  bool get isActive =>
      category != null ||
      tag != null ||
      favoritesOnly ||
      search.trim().isNotEmpty ||
      activityDate != null;

  DrawingFilter withCategory(String? value) => DrawingFilter(
        category: value,
        tag: tag,
        favoritesOnly: favoritesOnly,
        search: search,
        newestFirst: newestFirst,
        activityDate: activityDate,
      );

  DrawingFilter withTag(String? value) => DrawingFilter(
        category: category,
        tag: value,
        favoritesOnly: favoritesOnly,
        search: search,
        newestFirst: newestFirst,
        activityDate: activityDate,
      );

  DrawingFilter withFavoritesOnly(bool value) => DrawingFilter(
        category: category,
        tag: tag,
        favoritesOnly: value,
        search: search,
        newestFirst: newestFirst,
        activityDate: activityDate,
      );

  DrawingFilter withSearch(String value) => DrawingFilter(
        category: category,
        tag: tag,
        favoritesOnly: favoritesOnly,
        search: value,
        newestFirst: newestFirst,
        activityDate: activityDate,
      );

  DrawingFilter withNewestFirst(bool value) => DrawingFilter(
        category: category,
        tag: tag,
        favoritesOnly: favoritesOnly,
        search: search,
        newestFirst: value,
        activityDate: activityDate,
      );
}

/// Turns "Cat, #sketch , cat" into ["cat", "sketch"].
List<String> normalizeTags(String raw) {
  final Set<String> result = <String>{};
  for (final String part in raw.split(',')) {
    String tag = part.trim().toLowerCase();
    while (tag.startsWith('#')) {
      tag = tag.substring(1).trim();
    }
    if (tag.isEmpty) continue;
    if (tag.length > 30) tag = tag.substring(0, 30);
    result.add(tag);
  }
  return result.toList();
}
