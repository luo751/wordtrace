import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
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

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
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
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();

    return Scaffold(
      extendBody: true,
      body: LiquidAuroraBackground(
        accentHero: _index == 0,
        child: repo.loading
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: LiquidGlassSurface(
                    borderRadius: 28,
                    blur: 22,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 26,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          repo.initHint,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : IndexedStack(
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
      bottomNavigationBar: repo.loading
          ? null
          : LiquidGlassNavBar(
              items: _navItems,
              currentIndex: _index,
              onTap: (i) => setState(() => _index = i),
            ),
    );
  }
}
