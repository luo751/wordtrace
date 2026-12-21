import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../data/app_repository.dart';
import '../models.dart';
import '../services/update_service.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/update_dialog.dart';
import '../widgets/word_constellation.dart';
import 'favorites_page.dart';
import 'study_session_page.dart';
import 'word_search_page.dart';

export 'study_session_page.dart';

class StudyPage extends StatefulWidget {
  const StudyPage({
    super.key,
    this.onJumpToReview,
    this.launchProgress = 1.0,
    this.isLaunching = false,
  });

  final VoidCallback? onJumpToReview;
  final double launchProgress;
  final bool isLaunching;

  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  List<WordEntry> _globeWords = [];
  String _loadedBookId = '';
  bool _loadingGlobe = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadGlobeWords());
  }

  Future<void> _loadGlobeWords() async {
    if (!mounted || _loadingGlobe) return;
    final repo = context.read<AppRepository>();
    if (!repo.initialized) return;
    _loadingGlobe = true;
    try {
      final words = await repo.fetchConstellationWords(count: 10);
      if (!mounted) return;
      setState(() {
        _globeWords = words;
        if (words.isNotEmpty) {
          _loadedBookId = repo.currentBookId;
        }
      });
    } finally {
      _loadingGlobe = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    if (repo.initialized &&
        !_loadingGlobe &&
        (_loadedBookId != repo.currentBookId || _globeWords.isEmpty)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadGlobeWords());
    }

    final bookIdx = repo.allBooks.indexWhere((b) => b.id == repo.currentBookId);
    final bookNumber = (bookIdx < 0 ? 1 : bookIdx + 1).toString().padLeft(2, '0');

    final themeIcon = switch (repo.themeMode) {
      ThemeMode.system => Icons.brightness_auto_rounded,
      ThemeMode.light => Icons.light_mode_rounded,
      ThemeMode.dark => Icons.dark_mode_rounded,
    };
    final orderIcon = switch (repo.studyOrderMode) {
      StudyOrderMode.important => Icons.auto_awesome_rounded,
      StudyOrderMode.random => Icons.shuffle_rounded,
      StudyOrderMode.sequential => Icons.sort_by_alpha_rounded,
    };
    final orderShort = switch (repo.studyOrderMode) {
      StudyOrderMode.important => '核心',
      StudyOrderMode.random => '乱序',
      StudyOrderMode.sequential => '顺序',
    };

    final uiOpacity = ((widget.launchProgress - 0.52) / 0.48).clamp(0.0, 1.0);
    final uiEase = Curves.easeOutCubic.transform(uiOpacity);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 94),
        child: Column(
          children: [
            // 1. Clean floating top status bar (glides gently down from -16px)
            IgnorePointer(
              ignoring: uiOpacity < 0.9,
              child: Transform.translate(
                offset: Offset(0, -16 * (1 - uiEase)),
                child: Opacity(
                  opacity: uiOpacity,
                  child: Row(
                  children: [
                    _StatusBadgePill(
                      icon: Icons.bolt_rounded,
                      iconColor: repo.todayCheckedIn
                          ? AppColors.know
                          : AppColors.accentAmber,
                      text: '${repo.streakDays} 天',
                      showAlertDot: !repo.todayCheckedIn,
                    ),
                    const SizedBox(width: 10),
                    _StatusBadgePill(
                      icon: Icons.auto_stories_rounded,
                      iconColor:
                          isDark ? AppColors.primaryLight : AppColors.primary,
                      text: '${repo.bookLearnedWords} 词',
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: (repo.todayCheckedIn
                                ? AppColors.know
                                : AppColors.primary)
                            .withOpacity(isDark ? 0.22 : 0.12),
                      ),
                      child: Text(
                        repo.todayCheckedIn
                            ? '✓ 今日已打卡'
                            : '今日 ${repo.todayStudied}/${repo.dailyGoal}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: repo.todayCheckedIn
                              ? AppColors.know
                              : (isDark
                                  ? AppColors.primaryLight
                                  : AppColors.primary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ),
            const SizedBox(height: 8),

            // 2. Upper Stage: Seamless 3D Word Globe (flies from screen center to home slot)
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    right: 52,
                    child: WordConstellation(
                      words: _globeWords,
                      onTapWord: (w) => showWordPreviewSheet(context, w),
                      onRefresh: _loadGlobeWords,
                      launchProgress: widget.launchProgress,
                      isLaunching: widget.isLaunching,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 12,
                    child: IgnorePointer(
                      ignoring: uiOpacity < 0.9,
                      child: Transform.translate(
                        offset: Offset(20 * (1 - uiEase), 0),
                        child: Opacity(
                          opacity: uiOpacity,
                          child: _FloatingUtilityRail(
                          items: [
                            _RailAction(
                              icon: Icons.search_rounded,
                              label: '查词',
                              onTap: () => Navigator.of(context).push(
                                LiquidPageRoute(
                                  builder: (_) => const WordSearchPage(),
                                ),
                              ),
                            ),
                            _RailAction(
                              icon: orderIcon,
                              label: orderShort,
                              onTap: () async {
                                final next = await repo.cycleStudyOrderMode();
                                if (!context.mounted) return;
                                final tip = switch (next) {
                                  StudyOrderMode.important =>
                                    '背词顺序：核心必考词优先',
                                  StudyOrderMode.random => '背词顺序：全词库乱序',
                                  StudyOrderMode.sequential =>
                                    '背词顺序：A-Z 字母顺序',
                                };
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(tip),
                                      duration:
                                          const Duration(milliseconds: 1100),
                                    ),
                                  );
                              },
                            ),
                            _RailAction(
                              icon: themeIcon,
                              label: '主题',
                              onTap: () => repo.cycleThemeMode(),
                            ),
                            _RailAction(
                              icon: Icons.system_update_rounded,
                              label: '更新',
                              onTap: () => _manualCheckUpdate(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. Lower Bookmark-Tab Hero Study Card (glides up from +28px)
            IgnorePointer(
              ignoring: uiOpacity < 0.9,
              child: Transform.translate(
                offset: Offset(0, 28 * (1 - uiEase)),
                child: Opacity(
                  opacity: uiOpacity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(14),
                          ),
                          color: isDark
                              ? const Color(0xFF15243D)
                              : Colors.white.withOpacity(0.94),
                        ),
                        child: Text(
                          bookNumber,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkText
                                : AppColors.lightText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _showBookPickerSheet(context, repo);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(14),
                            ),
                            color: isDark
                                ? Colors.white.withOpacity(0.08)
                                : Colors.white.withOpacity(0.46),
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: subColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [Color(0xF015243D), Color(0xEC0F1B30)]
                          : const [Color(0xFAFFFFFF), Color(0xF0F4F8FF)],
                    ),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withOpacity(0.14)
                          : Colors.white.withOpacity(0.96),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isDark
                            ? Colors.black.withOpacity(0.32)
                            : const Color(0xFF1E40AF).withOpacity(0.08),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                        spreadRadius: -4,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => _showBookPickerSheet(context, repo),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  repo.currentBook.name,
                                  style: TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.4,
                                    color: isDark
                                        ? AppColors.darkText
                                        : AppColors.lightText,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.tune_rounded,
                                  size: 19,
                                  color: subColor,
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => _showGoalSheet(context, repo),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: isDark
                                    ? Colors.white.withOpacity(0.07)
                                    : const Color(0xFFEFF4FF),
                              ),
                              child: Text(
                                '目标 ${repo.dailyGoal}词/天',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: subColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  begin: 0,
                                  end: repo.bookProgress.clamp(0.0, 1.0),
                                ),
                                duration: const Duration(milliseconds: 480),
                                curve: Curves.easeOutQuart,
                                builder: (_, val, __) => LinearProgressIndicator(
                                  value: val,
                                  minHeight: 6,
                                  backgroundColor: isDark
                                      ? Colors.white.withOpacity(0.10)
                                      : const Color(0xFFE2E8F0),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: () => _showBookPickerSheet(context, repo),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${repo.bookLearnedWords}/${repo.bookTotalWords} 词',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: subColor,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: subColor,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: LiquidGlassButton(
                              filled: true,
                              tintColor: const Color(0xFF2563EB),
                              borderRadius: 999,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 15,
                              ),
                              onTap: () => _startNewStudySession(context, repo),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    '新学',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${repo.todayStudied}/${repo.dailyGoal} 词',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.86),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: LiquidGlassButton(
                              filled: true,
                              tintColor: const Color(0xFF2563EB),
                              borderRadius: 999,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 15,
                              ),
                              onTap: () => _startReviewOrJump(context, repo),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    '复习',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${repo.dueReviewCount} 待复习',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.86),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            ),
            ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startNewStudySession(
    BuildContext context,
    AppRepository repo,
  ) async {
    final words = await repo.fetchNewWordsForSession();
    if (!context.mounted) return;
    if (words.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('这本词书的新词已全部学完，可以点击 + 换一本词书！')),
      );
      return;
    }
    await Navigator.of(context).push(
      LiquidPageRoute(
        builder: (_) => StudySessionPage(
          title: '学习新词',
          words: words,
          isReview: false,
        ),
      ),
    );
  }

  Future<void> _startReviewOrJump(
    BuildContext context,
    AppRepository repo,
  ) async {
    if (repo.dueReviewCount == 0) {
      widget.onJumpToReview?.call();
      return;
    }
    final words = await repo.fetchDueReviewWords();
    if (!context.mounted) return;
    if (words.isEmpty) {
      widget.onJumpToReview?.call();
      return;
    }
    await Navigator.of(context).push(
      LiquidPageRoute(
        builder: (_) => StudySessionPage(
          title: '今日复习',
          words: words,
          isReview: true,
        ),
      ),
    );
  }

  Future<void> _showBookPickerSheet(
    BuildContext context,
    AppRepository repo,
  ) async {
    final stats = await repo.getAllBookStats();
    if (!context.mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final maxH = MediaQuery.of(ctx).size.height * 0.75;
        final bottomPad = MediaQuery.of(ctx).padding.bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(14, 0, 14, bottomPad + 14),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: LiquidGlassSurface(
              borderRadius: 28,
              enableBlur: true,
              blur: 16,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        color: Colors.grey.withOpacity(0.4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '选择词书',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final book in repo.allBooks) ...[
                            Builder(
                              builder: (_) {
                                final selected = book.id == repo.currentBookId;
                                final pair = stats[book.id] ?? (0, 0);
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: LiquidGlassButton(
                                    borderRadius: 20,
                                    tintColor:
                                        selected ? AppColors.primary : null,
                                    padding: const EdgeInsets.all(14),
                                    onTap: () {
                                      repo.setCurrentBook(book.id);
                                      Navigator.pop(ctx);
                                    },
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                book.name,
                                                style: TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: isDark
                                                      ? AppColors.darkText
                                                      : AppColors.lightText,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                '${book.description} · 已学 ${pair.$1}/${pair.$2}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: isDark
                                                      ? AppColors.darkSubText
                                                      : AppColors.lightSubText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (selected)
                                          const Icon(
                                            Icons.check_circle_rounded,
                                            color: AppColors.primary,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showGoalSheet(BuildContext context, AppRepository repo) async {
    const presets = [10, 15, 20, 30, 50];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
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
          content: Text('正在检查最新版本…'),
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

class _StatusBadgePill extends StatelessWidget {
  const _StatusBadgePill({
    required this.icon,
    required this.iconColor,
    required this.text,
    this.showAlertDot = false,
  });

  final IconData icon;
  final Color iconColor;
  final String text;
  final bool showAlertDot;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: isDark
                ? Colors.white.withOpacity(0.08)
                : Colors.white.withOpacity(0.68),
            border: Border.all(
              color: isDark
                  ? Colors.white.withOpacity(0.14)
                  : Colors.white.withOpacity(0.92),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 5),
              Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.darkText : AppColors.lightText,
                ),
              ),
            ],
          ),
        ),
        if (showAlertDot)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.forget,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }
}

class _RailAction {
  const _RailAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _FloatingUtilityRail extends StatelessWidget {
  const _FloatingUtilityRail({required this.items});

  final List<_RailAction> items;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 48,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: isDark
            ? Colors.white.withOpacity(0.08)
            : Colors.white.withOpacity(0.55),
        border: Border.all(
          color: isDark
              ? Colors.white.withOpacity(0.14)
              : Colors.white.withOpacity(0.88),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(items.length, (i) {
          final item = items[i];
          return Padding(
            padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 12),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                item.onTap();
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? Colors.white.withOpacity(0.10)
                          : Colors.white.withOpacity(0.85),
                    ),
                    child: Icon(
                      item.icon,
                      size: 17,
                      color: isDark ? AppColors.primaryLight : AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkSubText
                          : AppColors.lightSubText,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
