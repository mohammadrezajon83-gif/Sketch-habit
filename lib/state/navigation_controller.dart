import 'package:flutter/foundation.dart';

/// Which bottom tab is open. Lets any screen jump to another tab.
class NavigationController extends ChangeNotifier {
  int _index = 0;

  int get index => _index;

  void goTo(int index) {
    if (index == _index) return;
    _index = index;
    notifyListeners();
  }
}
