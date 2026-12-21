import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_repository.dart';
import '../services/update_service.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/update_dialog.dart';
import 'checkin_page.dart';
import 'favorites_page.dart';
import 'review_page.dart';
import 'study_page.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  late final AnimationController _launchCtrl;
  bool _launchStarted = false;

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
    _launchCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1080),
    );
    Future<void>.delayed(const Duration(seconds: 2), _cleanupOldApkCaches);
    Future<void>.delayed(const Duration(seconds: 3), _silentCheckUpdate);
  }

  @override
  void dispose() {
    _launchCtrl.dispose();
    super.dispose();
  }

  /// Automatically purge previously downloaded update APK files in cacheDir
  /// so app storage never bloats over time.
  Future<void> _cleanupOldApkCaches() async {
    try {
      final cacheDir = await UpdateService.getCacheDir();
      if (cacheDir == null) return;
      final dir = Directory(cacheDir);
      if (!await dir.exists()) return;
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
          await entity.delete();
        }
      }
    } catch (_) {
      // Ignore cleanup failures
    }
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

    // Once DB finishes loading, zoom the 3D crystal smoothly from icon size to 1.0
    if (!repo.loading && !_launchStarted) {
      _launchStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _launchCtrl.forward();
      });
    }

    return AnimatedBuilder(
      animation: _launchCtrl,
      builder: (context, _) {
        final curved = Curves.easeOutExpo.transform(_launchCtrl.value);
        final isLaunching = repo.loading || _launchCtrl.value < 1.0;
        final navOpacity = ((curved - 0.56) / 0.44).clamp(0.0, 1.0);

        return Scaffold(
          extendBody: true,
          body: LiquidAuroraBackground(
            accentHero: _index == 0,
            child: Stack(
              children: [
                IndexedStack(
                  index: _index,
                  children: [
                    StudyPage(
                      onJumpToReview: () => setState(() => _index = 1),
                      launchProgress: curved,
                      isLaunching: isLaunching,
                    ),
                    ReviewPage(
                      onJumpToStudy: () => setState(() => _index = 0),
                    ),
                    const CheckinPage(),
                    const FavoritesPage(),
                  ],
                ),
                if (repo.loading)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 110,
                    child: Center(
                      child: Text(
                        repo.initHint,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white70
                              : const Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          bottomNavigationBar: navOpacity <= 0.01
              ? null
              : Opacity(
                  opacity: navOpacity,
                  child: LiquidGlassNavBar(
                    items: _navItems,
                    currentIndex: _index,
                    onTap: (i) => setState(() => _index = i),
                  ),
                ),
        );
      },
    );
  }
}
