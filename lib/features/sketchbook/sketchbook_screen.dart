import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/widgets/common_widgets.dart';

class SketchbookScreen extends StatelessWidget {
  const SketchbookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navSketchbook)),
      body: const ComingSoonView(
        icon: Icons.photo_library,
        title: AppStrings.sketchbookTitle,
        message: AppStrings.sketchbookSoon,
      ),
    );
  }
}
