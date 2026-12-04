import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/strings/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/main_shell.dart';
import 'state/theme_controller.dart';

class SketchHabitApp extends StatelessWidget {
  const SketchHabitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ThemeController>(
      create: (_) => ThemeController(),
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
