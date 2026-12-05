/// All UI text lives here, so Persian can be added later.
class AppStrings {
  AppStrings._();

  static const String appName = 'Sketch Habit';

  // Navigation
  static const String navHome = 'Home';
  static const String navSketchbook = 'Sketchbook';
  static const String navProgress = 'Progress';
  static const String navAchievements = 'Achievements';
  static const String navSettings = 'Settings';

  // Placeholder screens
  static const String homeTitle = 'Your daily sketch starts here';
  static const String homeSoon =
      'Your streak and today\'s status will appear here soon.';
  static const String sketchbookTitle = 'Your sketchbook';
  static const String sketchbookSoon =
      'Your drawings will be collected here soon.';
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

  // Storage
  static const String settingsStorage = 'Storage';
  static const String dbLoading = 'Preparing your sketchbook storage...';
  static const String dbError = 'Storage could not start.';

  static String dbReady(int version, int tables) =>
      'Database ready (version $version, $tables tables)';
}
