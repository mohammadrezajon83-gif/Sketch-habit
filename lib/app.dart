import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/strings/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/main_shell.dart';
import 'state/db_controller.dart';
import 'state/theme_controller.dart';

class SketchHabitApp extends StatelessWidget {
  const SketchHabitApp({super.key, this.initDatabase = true});

  /// Tests pass false, because the real database needs a phone.
  final bool initDatabase;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>(
          create: (_) => ThemeController(),
        ),
        ChangeNotifierProvider<DbController>(
          lazy: false,
          create: (_) {
            final DbController controller = DbController();
            if (initDatabase) {
              controller.init();
            }
            return controller;
          },
        ),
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
