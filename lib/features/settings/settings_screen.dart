import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../state/db_controller.dart';
import '../../state/theme_controller.dart';
import '../data/data_screen.dart';
import 'info_screens.dart';
import 'reminders_screen.dart';
import 'streak_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeController controller = context.watch<ThemeController>();
    final DbController db = context.watch<DbController>();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    String dbText;
    switch (db.status) {
      case DbStatus.loading:
        dbText = AppStrings.dbLoading;
        break;
      case DbStatus.ready:
        dbText = AppStrings.dbReady(db.version, db.tableCount);
        break;
      case DbStatus.error:
        dbText = '${AppStrings.dbError}\n${db.errorMessage ?? ''}';
        break;
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navSettings)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.settingsAppearance,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s),
                Text(AppStrings.settingsTheme, style: textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.s),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        label: Text(AppStrings.themeLight),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        label: Text(AppStrings.themeDark),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        label: Text(AppStrings.themeSystem),
                      ),
                    ],
                    selected: {controller.mode},
                    onSelectionChanged: (Set<ThemeMode> selection) {
                      controller.setMode(selection.first);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) =>
                      const StreakSettingsScreen(),
                ),
              );
            },
            child: Row(
              children: [
                Icon(Icons.local_fire_department, color: scheme.primary),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.streakSettingsTitle,
                        style: textTheme.titleMedium,
                      ),
                      Text(
                        AppStrings.streakSettingsSubtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => const RemindersScreen(),
                ),
              );
            },
            child: Row(
              children: [
                Icon(Icons.notifications_outlined, color: scheme.primary),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.remindersTitle,
                        style: textTheme.titleMedium,
                      ),
                      Text(
                        AppStrings.remindersSubtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => const DataScreen(),
                ),
              );
            },
            child: Row(
              children: [
                Icon(Icons.backup_outlined, color: scheme.primary),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.dataTitle,
                        style: textTheme.titleMedium,
                      ),
                      Text(
                        AppStrings.dataSubtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.settingsStorage,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s),
                Text(dbText, style: textTheme.bodyMedium),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => const PrivacyScreen(),
                ),
              );
            },
            child: Row(
              children: [
                Icon(Icons.privacy_tip_outlined, color: scheme.primary),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppStrings.privacyTitle, style: textTheme.titleMedium),
                      Text(
                        AppStrings.privacySubtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => const AboutScreen(),
                ),
              );
            },
            child: Row(
              children: [
                Icon(Icons.info_outline, color: scheme.primary),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppStrings.aboutTitle, style: textTheme.titleMedium),
                      Text(
                        AppStrings.aboutSubtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
