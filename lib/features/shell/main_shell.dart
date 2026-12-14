import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../services/reminder_service.dart';
import '../../state/navigation_controller.dart';
import '../../state/rewards_controller.dart';
import '../../state/stats_controller.dart';
import '../../state/streak_controller.dart';
import '../achievements/achievements_screen.dart';
import '../achievements/widgets/celebration_dialog.dart';
import '../home/home_screen.dart';
import '../progress/progress_screen.dart';
import '../settings/settings_screen.dart';
import '../sketchbook/add_edit_drawing_screen.dart';
import '../sketchbook/sketchbook_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.listenToWidget = false});

  /// true in the real app: a tap on the home screen widget opens
  /// "Add drawing". (Tests leave it off.)
  final bool listenToWidget;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  static const List<Widget> _screens = [
    HomeScreen(),
    SketchbookScreen(),
    ProgressScreen(),
    AchievementsScreen(),
    SettingsScreen(),
  ];

  late final RewardsController _rewards;
  StreamSubscription<Uri?>? _widgetSubscription;
  bool _showingCelebration = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rewards = context.read<RewardsController>();
    _rewards.addListener(_onRewardsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRewardsChanged());
    if (widget.listenToWidget) _listenToWidget();
  }

  void _listenToWidget() {
    try {
      HomeWidget.initiallyLaunchedFromHomeWidget()
          .then(_openFromWidget)
          .catchError((Object _) {});
      _widgetSubscription = HomeWidget.widgetClicked.listen(
        _openFromWidget,
        onError: (Object _) {},
      );
    } catch (_) {}
  }

  void _openFromWidget(Uri? uri) {
    if (uri == null || uri.host != 'add') return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<bool>(
          builder: (BuildContext context) => const AddEditDrawingScreen(),
        ),
      );
    });
  }

  @override
  void dispose() {
    _widgetSubscription?.cancel();
    _rewards.removeListener(_onRewardsChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Shows new achievements and finished challenges, one pop-up at a time.
  void _onRewardsChanged() {
    if (!mounted || _showingCelebration || !_rewards.hasPending) return;
    _showingCelebration = true;
    final List<Celebration> items = _rewards.takePending();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showCelebrationDialog(context, items);
      _showingCelebration = false;
      _onRewardsChanged();
    });
  }

  /// When the app comes back to the screen, the date may have changed
  /// (for example after midnight), so everything is calculated again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<StreakController>().refresh();
      context.read<StatsController>().reload();
      _rewards.evaluateAll();
      context.read<ReminderService>().refresh().catchError((Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final NavigationController nav = context.watch<NavigationController>();
    return Scaffold(
      body: IndexedStack(index: nav.index, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: nav.index,
        onDestinationSelected: nav.goTo,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: AppStrings.navHome,
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: AppStrings.navSketchbook,
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: AppStrings.navProgress,
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: AppStrings.navAchievements,
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: AppStrings.navSettings,
          ),
        ],
      ),
    );
  }
}
