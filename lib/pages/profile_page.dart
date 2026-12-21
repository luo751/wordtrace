import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../data/app_repository.dart';
import '../models.dart';
import '../services/update_service.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/update_dialog.dart';
import 'checkin_page.dart';
import 'favorites_page.dart';
import 'review_page.dart';

/// Unified "我的" hub combining stats, compact check-in calendar, favorites,
/// memory-curve review, study preferences, and in-app updater.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.onJumpToStudy});

  final VoidCallback? onJumpToStudy;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _appVersion = '3.2.0';

  @override
  void initState() {
    super.initState();
    UpdateService.getCurrentVersion().then((v) {
      if (mounted) setState(() => _appVersion = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    final orderText = switch (repo.studyOrderMode) {
      StudyOrderMode.important => '核心优先',
      StudyOrderMode.random => '全库乱序',
      StudyOrderMode.sequential => 'A-Z 顺序',
    };
    final quizText =
        repo.studyQuizMode == StudyQuizMode.quiz ? '四选一选择题' : '经典闪卡';
    final themeText = switch (repo.themeMode) {
      ThemeMode.system => '跟随系统',
      ThemeMode.light => '液态浅色',
      ThemeMode.dark => '护眼深色',
    };

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 112),
        children: [
          LiquidGlassHeader(
            title: '我的',
            subtitle: '词迹 WordTrace · v$_appVersion',
          ),
          const SizedBox(height: 6),

          // 1. Overview Stats Card
          LiquidGlassSurface(
            borderRadius: 26,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Row(
              children: [
                _StatColumn(
                  value: '${repo.streakDays}',
                  unit: '天',
                  label: '连续打卡',
                  color: AppColors.accentAmber,
                ),
                _StatDivider(isDark: isDark),
                _StatColumn(
                  value: '${repo.totalCheckinDays}',
                  unit: '天',
                  label: '累计打卡',
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                ),
                _StatDivider(isDark: isDark),
                _StatColumn(
                  value: '${repo.bookLearnedWords}',
                  unit: '词',
                  label: '已背单词',
                  color: AppColors.know,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Learning Archive Group (Check-in Calendar, Favorites, Review)
          _SectionLabel('学习档案'),
          const SizedBox(height: 8),
          LiquidGlassSurface(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _ProfileRow(
                  icon: Icons.calendar_month_rounded,
                  iconColor: AppColors.primary,
                  title: '打卡日历与记录',
                  trailingText: repo.todayCheckedIn ? '今日已打卡' : '今日未打卡',
                  trailingColor: repo.todayCheckedIn ? AppColors.know : subColor,
                  onTap: () => Navigator.of(context).push(
                    LiquidPageRoute(
                      builder: (_) => const _SubPageScaffold(
                        child: CheckinPage(showBackButton: true),
                      ),
                    ),
                  ),
                ),
                _RowDivider(isDark: isDark),
                _ProfileRow(
                  icon: Icons.star_rounded,
                  iconColor: AppColors.accentAmber,
                  title: '我的收藏夹',
                  trailingText: '${repo.favoriteWords.length} 词',
                  onTap: () => Navigator.of(context).push(
                    LiquidPageRoute(
                      builder: (_) => const _SubPageScaffold(
                        child: FavoritesPage(showBackButton: true),
                      ),
                    ),
                  ),
                ),
                _RowDivider(isDark: isDark),
                _ProfileRow(
                  icon: Icons.autorenew_rounded,
                  iconColor: AppColors.know,
                  title: '记忆曲线与复习',
                  trailingText: '${repo.dueReviewCount} 待复习',
                  onTap: () => Navigator.of(context).push(
                    LiquidPageRoute(
                      builder: (_) => _SubPageScaffold(
                        child: ReviewPage(
                          showBackButton: true,
                          onJumpToStudy: () {
                            Navigator.pop(context);
                            widget.onJumpToStudy?.call();
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Preferences Group
          _SectionLabel('学习偏好与外观'),
          const SizedBox(height: 8),
          LiquidGlassSurface(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _ProfileRow(
                  icon: Icons.flag_rounded,
                  iconColor: AppColors.primary,
                  title: '每日新词目标',
                  trailingText: '${repo.dailyGoal} 词/天',
                  onTap: () => _showGoalSheet(context, repo),
                ),
                _RowDivider(isDark: isDark),
                _ProfileRow(
                  icon: Icons.shuffle_rounded,
                  iconColor: const Color(0xFF8B5CF6),
                  title: '背词出词顺序',
                  trailingText: orderText,
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    await repo.cycleStudyOrderMode();
                  },
                ),
                _RowDivider(isDark: isDark),
                _ProfileRow(
                  icon: Icons.quiz_rounded,
                  iconColor: AppColors.know,
                  title: '背词测验模式',
                  trailingText: quizText,
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    final next = repo.studyQuizMode == StudyQuizMode.quiz
                        ? StudyQuizMode.flashcard
                        : StudyQuizMode.quiz;
                    await repo.setStudyQuizMode(next);
                  },
                ),
                _RowDivider(isDark: isDark),
                _ProfileRow(
                  icon: Icons.dark_mode_rounded,
                  iconColor: AppColors.accentAmber,
                  title: '界面主题模式',
                  trailingText: themeText,
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    await repo.cycleThemeMode();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 4. App & Update
          _SectionLabel('关于与更新'),
          const SizedBox(height: 8),
          LiquidGlassSurface(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: _ProfileRow(
              icon: Icons.system_update_rounded,
              iconColor: AppColors.primary,
              title: '检查应用更新',
              trailingText: 'v$_appVersion',
              onTap: () => _manualCheckUpdate(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showGoalSheet(BuildContext context, AppRepository repo) async {
    const presets = [10, 15, 20, 30, 50];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          14,
          0,
          14,
          MediaQuery.of(ctx).padding.bottom + 14,
        ),
        child: LiquidGlassSurface(
          borderRadius: 28,
          enableBlur: true,
          blur: 16,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '每日新词目标',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                '完成每日新词目标后，会自动点亮当天的打卡标记。',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(ctx).brightness == Brightness.dark
                      ? AppColors.darkSubText
                      : AppColors.lightSubText,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: presets.map((g) {
                  final active = repo.dailyGoal == g;
                  return LiquidGlassButton(
                    filled: active,
                    tintColor: AppColors.primary,
                    borderRadius: 16,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 11,
                    ),
                    onTap: () {
                      repo.setDailyGoal(g);
                      Navigator.pop(ctx);
                    },
                    child: Text(
                      '$g 词/天',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _manualCheckUpdate(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('正在通过高速 CDN 检查最新版本…'),
          duration: Duration(seconds: 10),
        ),
      );
    final res = await UpdateService.checkForUpdate();
    if (!context.mounted) return;
    messenger.hideCurrentSnackBar();

    if (res.errorMessage != null) {
      messenger.showSnackBar(SnackBar(content: Text(res.errorMessage!)));
      return;
    }
    if (res.hasUpdate && res.latest != null) {
      await showUpdateDialog(
        context,
        currentVersion: res.currentVersion,
        release: res.latest!,
      );
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text('当前已是最新版本 (v${res.currentVersion})')),
      );
    }
  }
}

class _SubPageScaffold extends StatelessWidget {
  const _SubPageScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LiquidAuroraBackground(child: child),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.darkSubText : AppColors.lightSubText,
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.value,
    required this.unit,
    required this.label,
    required this.color,
  });

  final String value;
  final String unit;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(width: 2),
              Text(
                unit,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.darkSubText : AppColors.lightSubText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: isDark ? AppColors.darkSubText : AppColors.lightSubText,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      color: isDark
          ? Colors.white.withOpacity(0.08)
          : const Color(0xFFCBD5E1).withOpacity(0.55),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 54, right: 16),
      child: Divider(
        height: 1,
        color: isDark
            ? Colors.white.withOpacity(0.07)
            : const Color(0xFFCBD5E1).withOpacity(0.45),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.trailingText,
    required this.onTap,
    this.trailingColor,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String trailingText;
  final VoidCallback onTap;
  final Color? trailingColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: iconColor.withOpacity(isDark ? 0.20 : 0.12),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.darkText : AppColors.lightText,
                ),
              ),
            ),
            Text(
              trailingText,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: trailingColor ?? subColor,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: subColor),
          ],
        ),
      ),
    );
  }
}
