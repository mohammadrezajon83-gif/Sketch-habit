import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:provider/provider.dart';

import 'core/strings/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'data/database/app_database.dart';
import 'data/repositories/achievement_repository.dart';
import 'data/repositories/annual_repository.dart';
import 'data/repositories/challenge_repository.dart';
import 'data/repositories/drawing_repository.dart';
import 'data/repositories/freeze_repository.dart';
import 'data/repositories/memories_repository.dart';
import 'data/repositories/mood_repository.dart';
import 'data/repositories/prompt_repository.dart';
import 'data/repositories/session_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/skill_repository.dart';
import 'data/repositories/stats_repository.dart';
import 'data/repositories/streak_repository.dart';
import 'features/shell/main_shell.dart';
import 'services/annual_book_builder.dart';
import 'services/app_reloader.dart';
import 'services/backup_service.dart';
import 'services/export_service.dart';
import 'services/image_storage_service.dart';
import 'services/notification_gateway.dart';
import 'services/reminder_service.dart';
import 'services/startup_tasks.dart';
import 'services/widget_sync.dart';
import 'state/db_controller.dart';
import 'state/drawings_controller.dart';
import 'state/mood_controller.dart';
import 'state/navigation_controller.dart';
import 'state/prompts_controller.dart';
import 'state/rewards_controller.dart';
import 'state/session_controller.dart';
import 'state/stats_controller.dart';
import 'state/streak_controller.dart';
import 'state/theme_controller.dart';

class SketchHabitApp extends StatefulWidget {
  const SketchHabitApp({super.key, this.initDatabase = true});

  /// Tests pass false, because the real database needs a phone.
  final bool initDatabase;

  @override
  State<SketchHabitApp> createState() => _SketchHabitAppState();
}

class _SketchHabitAppState extends State<SketchHabitApp> {
  late final DatabaseProvider _db;
  late final ImageStorageService _storage;
  late final DrawingRepository _drawingRepository;
  late final StreakRepository _streakRepository;
  late final FreezeRepository _freezeRepository;
  late final SettingsRepository _settingsRepository;
  late final StatsRepository _statsRepository;
  late final SessionRepository _sessionRepository;
  late final PromptRepository _promptRepository;
  late final SkillRepository _skillRepository;
  late final AchievementRepository _achievementRepository;
  late final ChallengeRepository _challengeRepository;
  late final MoodRepository _moodRepository;
  late final MemoriesRepository _memoriesRepository;
  late final AnnualRepository _annualRepository;
  late final BackupService _backupService;
  late final ReminderService _reminderService;
  final WidgetSync _widgetSync = WidgetSync();
  late final ExportService _exportService;
  late final AnnualBookBuilder _bookBuilder;
  late final ThemeController _themeController;
  late final NavigationController _navigationController;
  late final DbController _dbController;
  late final StatsController _statsController;
  late final StreakController _streakController;
  late final DrawingsController _drawingsController;
  late final SessionController _sessionController;
  late final PromptsController _promptsController;
  late final RewardsController _rewardsController;
  late final MoodController _moodController;

  @override
  void initState() {
    super.initState();
    final DatabaseProvider db = () => AppDatabase.instance.database;
    _db = db;

    _storage = ImageStorageService();
    _drawingRepository = DrawingRepository(db);
    _streakRepository = StreakRepository(db);
    _freezeRepository = FreezeRepository(db);
    _settingsRepository = SettingsRepository(db);
    _statsRepository = StatsRepository(db);
    _sessionRepository = SessionRepository(db);
    _promptRepository = PromptRepository(db);
    _skillRepository = SkillRepository(db);
    _achievementRepository = AchievementRepository(db);
    _challengeRepository = ChallengeRepository(db);
    _moodRepository = MoodRepository(db);
    _memoriesRepository = MemoriesRepository(db);
    _annualRepository = AnnualRepository(db, _memoriesRepository);
    Future<Directory> temp() => getTemporaryDirectory();
    _backupService = BackupService(dbProvider: db, storage: _storage, tempDir: temp);
    _exportService = ExportService(dbProvider: db, storage: _storage, tempDir: temp);
    _bookBuilder = AnnualBookBuilder(storage: _storage);
    _reminderService = ReminderService(
      dbProvider: db,
      gateway: LocalNotificationGateway(),
    );
    _themeController = ThemeController(onChanged: _saveTheme);
    _navigationController = NavigationController();
    _dbController = DbController();
    _statsController = StatsController(
      repository: _statsRepository,
      enabled: widget.initDatabase,
    );
    _streakController = StreakController(
      repository: _streakRepository,
      freezeRepository: _freezeRepository,
      settingsRepository: _settingsRepository,
      enabled: widget.initDatabase,
    );
    _drawingsController = DrawingsController(
      repository: _drawingRepository,
      storage: _storage,
      onDataChanged: _onDataChanged,
      enabled: widget.initDatabase,
    );

    _sessionController = SessionController(
      repository: _sessionRepository,
      onDataChanged: _onDataChanged,
      reminders: _reminderService,
      enabled: widget.initDatabase,
    );
    _promptsController = PromptsController(
      repository: _promptRepository,
      enabled: widget.initDatabase,
    );
    _rewardsController = RewardsController(
      achievements: _achievementRepository,
      challenges: _challengeRepository,
      enabled: widget.initDatabase,
    );
    _moodController = MoodController(
      repository: _moodRepository,
      enabled: widget.initDatabase,
    );

    if (widget.initDatabase) {
      _dbController.init();
      _sessionController.load();
      _promptsController.init();
      _streakController.refresh();
      _statsController.reload();
      _drawingsController.reload();
      _moodController.refresh();
      _loadTheme();
      _streakController.addListener(_syncWidget);
      removeLeftoverImageFiles(dbProvider: db, storage: _storage);
      _reminderService.refresh().catchError((Object _) {});
      // Run last: it needs the streak record to be up to date.
      _streakController.refresh().then((_) => _rewardsController.evaluateAll());
    }
  }

  /// Keeps the home screen widget up to date.
  void _syncWidget() {
    final summary = _streakController.summary;
    if (summary == null) return;
    _widgetSync.push(
      streak: summary.result.currentStreak,
      drawnToday: summary.result.activeToday,
    );
  }

  Future<void> _saveTheme(ThemeMode mode) async {
    try {
      final Database database = await _db();
      await SettingsStore.set(database, 'theme_mode', mode.name);
    } catch (_) {}
  }

  Future<void> _loadTheme() async {
    try {
      final Database database = await _db();
      final String? text = await SettingsStore.get(database, 'theme_mode');
      _themeController.restore(themeModeFromText(text));
    } catch (_) {}
  }

  /// After a restore: every part of the app reads its data again.
  Future<void> _reloadEverything() async {
    await _drawingsController.reload();
    await _streakController.refresh();
    await _statsController.reload();
    await _sessionController.load();
    await _promptsController.init();
    await _moodController.refresh();
    await _rewardsController.evaluateAll();
  }

  /// Called after any drawing is added, edited or deleted.
  Future<void> _onDataChanged() async {
    await _streakController.refresh();
    await _statsController.reload();
    await _rewardsController.evaluateAll();
    try {
      await _reminderService.refresh();
    } catch (_) {}
  }

  @override
  void dispose() {
    _streakController.removeListener(_syncWidget);
    _moodController.dispose();
    _rewardsController.dispose();
    _promptsController.dispose();
    _sessionController.dispose();
    _drawingsController.dispose();
    _streakController.dispose();
    _statsController.dispose();
    _dbController.dispose();
    _navigationController.dispose();
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: _themeController),
        ChangeNotifierProvider<NavigationController>.value(
          value: _navigationController,
        ),
        ChangeNotifierProvider<DbController>.value(value: _dbController),
        ChangeNotifierProvider<StreakController>.value(
          value: _streakController,
        ),
        ChangeNotifierProvider<StatsController>.value(value: _statsController),
        ChangeNotifierProvider<SessionController>.value(
          value: _sessionController,
        ),
        ChangeNotifierProvider<PromptsController>.value(
          value: _promptsController,
        ),
        ChangeNotifierProvider<RewardsController>.value(
          value: _rewardsController,
        ),
        ChangeNotifierProvider<MoodController>.value(value: _moodController),
        Provider<SkillRepository>.value(value: _skillRepository),
        Provider<MemoriesRepository>.value(value: _memoriesRepository),
        Provider<AnnualRepository>.value(value: _annualRepository),
        Provider<BackupService>.value(value: _backupService),
        Provider<ReminderService>.value(value: _reminderService),
        Provider<ExportService>.value(value: _exportService),
        Provider<AnnualBookBuilder>.value(value: _bookBuilder),
        Provider<AppReloader>.value(value: AppReloader(_reloadEverything)),
        ChangeNotifierProvider<DrawingsController>.value(
          value: _drawingsController,
        ),
        Provider<ImageStorageService>.value(value: _storage),
      ],
      child: Consumer<ThemeController>(
        builder: (context, themeController, _) {
          return MaterialApp(
            title: AppStrings.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeController.mode,
            home: MainShell(listenToWidget: widget.initDatabase),
          );
        },
      ),
    );
  }
}
