import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/widgets/common_widgets.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navProgress)),
      body: const ComingSoonView(
        icon: Icons.insights,
        title: AppStrings.progressTitle,
        message: AppStrings.progressSoon,
      ),
    );
  }
}
