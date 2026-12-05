/// All UI text lives here, so Persian can be added later.
class AppStrings {
  AppStrings._();

  static const String appName = 'Sketch Habit';

  static const List<String> monthsShort = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  // Navigation
  static const String navHome = 'Home';
  static const String navSketchbook = 'Sketchbook';
  static const String navProgress = 'Progress';
  static const String navAchievements = 'Achievements';
  static const String navSettings = 'Settings';

  // Placeholder screens
  static const String progressTitle = 'Your progress';
  static const String progressSoon = 'Stats and charts will appear here soon.';
  static const String achievementsTitle = 'Your badges';
  static const String achievementsSoon =
      'Your achievements will be collected here soon.';

  // Settings
  static const String settingsAppearance = 'Appearance';
  static const String settingsTheme = 'Theme';
  static const String themeLight = 'Light';
  static const String themeDark = 'Dark';
  static const String themeSystem = 'System';
  static const String settingsStorage = 'Storage';
  static const String dbLoading = 'Preparing your sketchbook storage...';
  static const String dbError = 'Storage could not start.';

  static String dbReady(int version, int tables) =>
      'Database ready (version $version, $tables tables)';

  // Common
  static const String cancel = 'Cancel';
  static const String retry = 'Try again';
  static const String untitled = 'Untitled';

  // Home
  static const String homeToday = 'Today';
  static const String homeTodayDone = 'You drew today. Well done!';
  static const String homeTodayPending = 'Not drawn yet today';
  static const String homeLogToday = 'Log Today\'s Drawing';
  static const String homeAddAnother = 'Add another drawing';
  static const String homeMessageStart =
      'Draw something small today to start your streak.';
  static const String homeMessageKeep =
      'A quick sketch keeps your streak alive.';
  static const String homeMessageDone = 'Your streak is safe for today.';
  static const String homeLoading = 'Loading your streak...';
  static const String homeError = 'Could not load your streak.';
  static const String statLongest = 'Longest streak';
  static const String statTotalDays = 'Drawing days';

  static String streakDays(int days) =>
      days == 1 ? '1 Day Streak' : '$days Day Streak';

  static String streakCalendarSpan(int days) =>
      'Spans $days calendar days (rest and freeze days included)';

  // Sketchbook
  static const String addDrawing = 'Add drawing';
  static const String searchHint = 'Search title, notes or tags';
  static const String filterFavorites = 'Favorites';
  static const String filterCategory = 'Category';
  static const String filterTag = 'Tag';
  static const String filterAll = 'All';
  static const String sortNewest = 'Newest first';
  static const String sortOldest = 'Oldest first';
  static const String viewGrid = 'Grid view';
  static const String viewList = 'List view';
  static const String sketchbookEmptyTitle = 'No drawings yet';
  static const String sketchbookEmptyMessage =
      'Add your first drawing and start your sketchbook.';
  static const String sketchbookNothingTitle = 'Nothing found';
  static const String sketchbookNothingMessage =
      'Try a different search or clear the filters.';
  static const String noTagsYet = 'No tags yet.';
  static const String loadError = 'Could not load your drawings.';
  static const String missingImage = 'Image file not found';

  // Add / edit
  static const String addDrawingTitle = 'New drawing';
  static const String editDrawingTitle = 'Edit drawing';
  static const String takePhoto = 'Take photo';
  static const String chooseGallery = 'Gallery';
  static const String rotate = 'Rotate';
  static const String noPhotoYet = 'Add a photo of your drawing';
  static const String photoRequired = 'Please add a photo first.';
  static const String fieldTitle = 'Title (optional)';
  static const String fieldNotes = 'Notes (optional)';
  static const String fieldCategory = 'Category';
  static const String categoryNone = 'None';
  static const String fieldTags = 'Tags (separated by commas)';
  static const String fieldDuration = 'Duration (minutes)';
  static const String fieldDate = 'Date';
  static const String fieldFavorite = 'Favorite';
  static const String fieldSkills = 'Skills practiced';
  static const String compressTitle = 'Compress image';
  static const String compressExplain =
      'Off: the full-quality original is kept. On: large photos are '
      'shrunk (max 2048 px) and saved as JPEG. Files are much smaller, '
      'with slightly less detail.';
  static const String rotateExplain =
      'Rotating saves the image again as JPEG at high quality.';
  static const String save = 'Save';
  static const String saving = 'Saving...';

  static String pickError(String details) =>
      'Could not get the photo. $details';

  static String saveError(String details) => 'Could not save. $details';

  // Detail
  static const String detailEdit = 'Edit';
  static const String detailDelete = 'Delete';
  static const String detailFavorite = 'Favorite';
  static const String deleteTitle = 'Delete this drawing?';
  static const String deleteMessage =
      'The image and its details will be removed from this phone. '
      'This cannot be undone.';
  static const String deleteConfirm = 'Delete';
  static const String deleted = 'Drawing deleted';
  static const String notFound = 'This drawing could not be found.';
  static const String compressedCopy = 'Compressed copy';
  static const String labelNotes = 'Notes';
  static const String labelTags = 'Tags';
  static const String labelSkills = 'Skills';

  static String minutesLabel(int minutes) => '$minutes min';

  // Labels for stored ids
  static String categoryLabel(String id) {
    switch (id) {
      case 'anatomy':
        return 'Anatomy';
      case 'portrait':
        return 'Portrait';
      case 'gesture_drawing':
        return 'Gesture Drawing';
      case 'perspective':
        return 'Perspective';
      case 'still_life':
        return 'Still Life';
      case 'objects':
        return 'Objects';
      case 'animals':
        return 'Animals';
      case 'imagination':
        return 'Imagination';
      case 'composition':
        return 'Composition';
      case 'light_and_shadow':
        return 'Light and Shadow';
      default:
        return id;
    }
  }

  static String skillLabel(String id) {
    switch (id) {
      case 'anatomy':
        return 'Anatomy';
      case 'portrait':
        return 'Portrait';
      case 'perspective':
        return 'Perspective';
      case 'gesture_drawing':
        return 'Gesture Drawing';
      case 'composition':
        return 'Composition';
      case 'line_quality':
        return 'Line Quality';
      case 'light_and_shadow':
        return 'Light and Shadow';
      case 'color':
        return 'Color';
      case 'figure_drawing':
        return 'Figure Drawing';
      case 'still_life':
        return 'Still Life';
      default:
        return id;
    }
  }
}
