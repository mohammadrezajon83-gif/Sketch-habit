import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/widgets/common_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.appName)),
      body: const ComingSoonView(
        icon: Icons.local_fire_department,
        title: AppStrings.homeTitle,
        message: AppStrings.homeSoon,
      ),
    );
  }
}
