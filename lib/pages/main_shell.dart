import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_repository.dart';
import '../services/update_service.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/update_dialog.dart';
import '../widgets/word_constellation.dart';
import 'checkin_page.dart';
import 'favorites_page.dart';
import 'review_page.dart';
import 'study_page.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  bool _minSplashDone = false;

  static const _navItems = [
    LiquidNavItem(
      label: '学习',
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
    ),
    LiquidNavItem(
      label: '复习',
      icon: Icons.autorenew_rounded,
      activeIcon: Icons.autorenew_rounded,
    ),
    LiquidNavItem(
      label: '打卡',
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_month_rounded,
    ),
    LiquidNavItem(
      label: '收藏',
      icon: Icons.star_outline_rounded,
      activeIcon: Icons.star_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Brief smooth 3D crystal spin on launch, then seamless handoff to home globe
    Future<void>.delayed(const Duration(milliseconds: 850), () {
      if (mounted) setState(() => _minSplashDone = true);
    });
    Future<void>.delayed(const Duration(seconds: 3), _silentCheckUpdate);
  }

  Future<void> _silentCheckUpdate() async {
    if (!mounted) return;
    final res = await UpdateService.checkForUpdate();
    if (!mounted) return;
    if (res.hasUpdate && res.latest != null) {
      await showUpdateDialog(
        context,
        currentVersion: res.currentVersion,
        release: res.latest!,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final showSplash = repo.loading || !_minSplashDone;

    return Scaffold(
      extendBody: true,
      body: LiquidAuroraBackground(
        accentHero: _index == 0,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 520),
          switchInCurve: Curves.easeOutQuart,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(animation),
              child: child,
            ),
          ),
          child: showSplash
              ? SpinningCrystalSplash(
                  key: const ValueKey('crystal_splash'),
                  statusText: repo.loading ? repo.initHint : 'WordTrace',
                )
              : IndexedStack(
                  key: const ValueKey('main_tabs'),
                  index: _index,
                  children: [
                    StudyPage(
                      onJumpToReview: () => setState(() => _index = 1),
                    ),
                    ReviewPage(
                      onJumpToStudy: () => setState(() => _index = 0),
                    ),
                    const CheckinPage(),
                    const FavoritesPage(),
                  ],
                ),
        ),
      ),
      bottomNavigationBar: showSplash
          ? null
          : LiquidGlassNavBar(
              items: _navItems,
              currentIndex: _index,
              onTap: (i) => setState(() => _index = i),
            ),
    );
  }
}
