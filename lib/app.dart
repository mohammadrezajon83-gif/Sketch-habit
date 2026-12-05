import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/strings/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'data/database/app_database.dart';
import 'data/repositories/drawing_repository.dart';
import 'data/repositories/streak_repository.dart';
import 'features/shell/main_shell.dart';
import 'services/image_storage_service.dart';
import 'state/db_controller.dart';
import 'state/drawings_controller.dart';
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
  late final ImageStorageService _storage;
  late final DrawingRepository _drawingRepository;
  late final StreakRepository _streakRepository;
  late final ThemeController _themeController;
  late final DbController _dbController;
  late final StreakController _streakController;
  late final DrawingsController _drawingsController;

  @override
  void initState() {
    super.initState();
    _storage = ImageStorageService();
    _drawingRepository = DrawingRepository(() => AppDatabase.instance.database);
    _streakRepository = StreakRepository(() => AppDatabase.instance.database);
    _themeController = ThemeController();
    _dbController = DbController();
    _streakController = StreakController(
      repository: _streakRepository,
      enabled: widget.initDatabase,
    );
    _drawingsController = DrawingsController(
      repository: _drawingRepository,
      storage: _storage,
      onDataChanged: _streakController.refresh,
      enabled: widget.initDatabase,
    );

    if (widget.initDatabase) {
      _dbController.init();
      _streakController.refresh();
      _drawingsController.reload();
    }
  }

  @override
  void dispose() {
    _drawingsController.dispose();
    _streakController.dispose();
    _dbController.dispose();
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: _themeController),
        ChangeNotifierProvider<DbController>.value(value: _dbController),
        ChangeNotifierProvider<StreakController>.value(
          value: _streakController,
        ),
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
            home: const MainShell(),
          );
        },
      ),
    );
  }
}
