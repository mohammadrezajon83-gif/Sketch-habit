import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/widgets/common_widgets.dart';

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navAchievements)),
      body: const ComingSoonView(
        icon: Icons.emoji_events,
        title: AppStrings.achievementsTitle,
        message: AppStrings.achievementsSoon,
      ),
    );
  }
}
