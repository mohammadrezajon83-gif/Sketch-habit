import 'package:flutter/material.dart';

ThemeMode themeModeFromText(String? text) {
  switch (text) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

class ThemeController extends ChangeNotifier {
  ThemeController({this.onChanged});

  /// Called when the USER changes the theme, so it can be saved.
  final Future<void> Function(ThemeMode mode)? onChanged;

  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  void setMode(ThemeMode newMode) {
    if (newMode == _mode) return;
    _mode = newMode;
    notifyListeners();
    onChanged?.call(newMode);
  }

  /// Puts back the saved theme at start-up (nothing is saved again).
  void restore(ThemeMode saved) {
    if (saved == _mode) return;
    _mode = saved;
    notifyListeners();
  }
}
