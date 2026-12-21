import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../data/app_repository.dart';
import '../models.dart';
import '../services/speech_service.dart';
import '../services/update_service.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/recall_buttons.dart';
import '../widgets/update_dialog.dart';
import '../widgets/word_detail_card.dart';
import 'word_search_page.dart';

class StudyPage extends StatelessWidget {
  const StudyPage({super.key, this.onJumpToReview});

  final VoidCallback? onJumpToReview;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    final themeIcon = switch (repo.themeMode) {
      ThemeMode.system => Icons.brightness_auto_rounded,
      ThemeMode.light => Icons.light_mode_rounded,
      ThemeMode.dark => Icons.dark_mode_rounded,
    };
    final themeLabel = switch (repo.themeMode) {
      ThemeMode.system => '自动',
      ThemeMode.light => '浅色',
      ThemeMode.dark => '深色',
    };

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 112),
        children: [
          // Light-weight top bar replacing heavy BlueHeader
          Row(
            children: [
              LiquidGlassPill(
                onTap: () => _showBookPickerSheet(context, repo),
                tintColor: AppColors.primary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 16,
                      color: isDark ? AppColors.primaryLight : AppColors.primary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      repo.currentBook.name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.darkText : AppColors.lightText,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: subColor,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              LiquidGlassPill(
                onTap: () => Navigator.of(context).push(
                  LiquidPageRoute(builder: (_) => const WordSearchPage()),
                ),
                padding: const EdgeInsets.all(9),
                child: Icon(
                  Icons.search_rounded,
                  size: 19,
                  color: isDark ? AppColors.darkText : AppColors.lightText,
                ),
              ),
              const SizedBox(width: 8),
              LiquidGlassPill(
                onTap: () {
                  repo.cycleThemeMode();
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text('已切换主题模式：$themeLabel → 下一模式'),
                        duration: const Duration(milliseconds: 1200),
                      ),
                    );
                },
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(themeIcon, size: 17, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Text(
                      themeLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.darkText : AppColors.lightText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Hero Liquid Glass Today Task Card
          LiquidGlassSurface(
            borderRadius: 30,
            blur: 24,
            tintColor: repo.todayCheckedIn ? AppColors.know : AppColors.primary,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: (repo.todayCheckedIn
                                      ? AppColors.know
                                      : AppColors.primary)
                                  .withOpacity(isDark ? 0.28 : 0.14),
                            ),
                            child: Text(
                              repo.todayCheckedIn ? '今日打卡已点亮' : '今日新词计划',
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
                          const SizedBox(height: 12),
                          Text(
                            repo.todayCheckedIn
                                ? '今日目标已完成'
                                : '还差 ${repo.remainingNewGoal} 词点亮打卡',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: isDark
                                  ? AppColors.darkText
                                  : AppColors.lightText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '今日已学 ${repo.todayStudied} 词 · 复习 ${repo.todayReviewed} 词',
                            style: TextStyle(fontSize: 13, color: subColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    _LiquidProgressRing(
                      progress: repo.todayGoalProgress,
                      centerText: '${repo.todayStudied}/${repo.dailyGoal}',
                      color: repo.todayCheckedIn
                          ? AppColors.know
                          : AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: LiquidGlassButton(
                        filled: true,
                        tintColor: repo.todayCheckedIn
                            ? AppColors.know
                            : AppColors.primary,
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        onTap: () => _startNewStudySession(context, repo),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              repo.todayStudied == 0
                                  ? '开始学习新词'
                                  : (repo.todayCheckedIn
                                      ? '再学一组新词'
                                      : '继续学习新词'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    LiquidGlassButton(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 15,
                      ),
                      onTap: () => _showGoalSheet(context, repo),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            size: 20,
                            color: isDark
                                ? AppColors.primaryLight
                                : AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Quick Metrics Row: Review & Streak
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: onJumpToReview,
                  child: LiquidGlassSurface(
                    borderRadius: 24,
                    blur: 18,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.autorenew_rounded,
                              size: 18,
                              color: repo.dueReviewCount > 0
                                  ? AppColors.accentAmber
                                  : AppColors.know,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '待复习',
                              style: TextStyle(fontSize: 13, color: subColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${repo.dueReviewCount}',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkText
                                : AppColors.lightText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          repo.dueReviewCount > 0 ? '按记忆曲线安排' : '今日已清空',
                          style: TextStyle(fontSize: 11.5, color: subColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LiquidGlassSurface(
                  borderRadius: 24,
                  blur: 18,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            size: 18,
                            color: AppColors.accentAmber,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '连续打卡',
                            style: TextStyle(fontSize: 13, color: subColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${repo.streakDays}',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkText
                                  : AppColors.lightText,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '天',
                            style: TextStyle(fontSize: 13, color: subColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '累计已打卡 ${repo.totalCheckinDays} 天',
                        style: TextStyle(fontSize: 11.5, color: subColor),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Book Progress Card
          LiquidGlassSurface(
            borderRadius: 24,
            blur: 18,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '词书进度',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.darkText : AppColors.lightText,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(repo.bookProgress * 100).toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.primaryLight : AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: repo.bookProgress,
                    minHeight: 9,
                    backgroundColor: isDark
                        ? Colors.white.withOpacity(0.10)
                        : AppColors.primary.withOpacity(0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isDark ? AppColors.primaryLight : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      '已学 ${repo.bookLearnedWords} / 共 ${repo.bookTotalWords} 词',
                      style: TextStyle(fontSize: 12.5, color: subColor),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        final next = await repo.cycleStudyOrderMode();
                        if (!context.mounted) return;
                        final tip = switch (next) {
                          StudyOrderMode.important => '已切换：核心必考词优先',
                          StudyOrderMode.random => '已切换：全词库乱序背词',
                          StudyOrderMode.sequential => '已切换：A-Z 顺序背词',
                        };
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(tip),
                              duration: const Duration(milliseconds: 1100),
                            ),
                          );
                      },
                      child: Builder(
                        builder: (_) {
                          final (label, tint) = switch (repo.studyOrderMode) {
                            StudyOrderMode.important => (
                                '★ 核心优先',
                                AppColors.accentAmber,
                              ),
                            StudyOrderMode.random => (
                                '⇄ 乱序背词',
                                isDark ? AppColors.primaryLight : AppColors.primary,
                              ),
                            StudyOrderMode.sequential => (
                                'A-Z 顺序',
                                subColor,
                              ),
                          };
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: tint.withOpacity(isDark ? 0.18 : 0.12),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: tint,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => _showBookPickerSheet(context, repo),
                      child: Text(
                        '换词书',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.primaryLight
                              : AppColors.primary,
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
        const SnackBar(content: Text('这本词书的新词已全部学完，可以换一本词书继续学习！')),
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

  Future<void> _showBookPickerSheet(
    BuildContext context,
    AppRepository repo,
  ) async {
    final stats = await repo.getAllBookStats();
    if (!context.mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
        child: LiquidGlassSurface(
          borderRadius: 28,
          blur: 26,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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
              for (final book in repo.allBooks) ...[
                Builder(
                  builder: (_) {
                    final selected = book.id == repo.currentBookId;
                    final pair = stats[book.id] ?? (0, 0);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: LiquidGlassButton(
                        borderRadius: 20,
                        tintColor: selected ? AppColors.primary : null,
                        padding: const EdgeInsets.all(14),
                        onTap: () {
                          repo.setCurrentBook(book.id);
                          Navigator.pop(ctx);
                        },
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
          blur: 26,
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
              const SizedBox(height: 18),
              Divider(color: Colors.grey.withOpacity(0.22), height: 1),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: LiquidGlassButton(
                  borderRadius: 16,
                  tintColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _manualCheckUpdate(context);
                  },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.system_update_rounded,
                          size: 18, color: AppColors.primary),
                      SizedBox(width: 7),
                      Text(
                        '检查词迹应用更新',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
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

class _LiquidProgressRing extends StatelessWidget {
  const _LiquidProgressRing({
    required this.progress,
    required this.centerText,
    required this.color,
  });

  final double progress;
  final String centerText;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 78,
      height: 78,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 620),
        curve: Curves.easeOutQuart,
        builder: (context, animatedValue, _) {
          return Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(78, 78),
                painter: _RingPainter(
                  progress: animatedValue,
                  color: color,
                  trackColor: isDark
                      ? Colors.white.withOpacity(0.12)
                      : Colors.white.withOpacity(0.75),
                ),
              ),
              Text(
                centerText,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.darkText : AppColors.lightText,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    canvas.drawCircle(center, radius, trackPaint);

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Immersive Liquid Glass Study / Review Session Page
class StudySessionPage extends StatefulWidget {
  const StudySessionPage({
    super.key,
    required this.title,
    required this.words,
    required this.isReview,
  });

  final String title;
  final List<WordEntry> words;
  final bool isReview;

  @override
  State<StudySessionPage> createState() => _StudySessionPageState();
}

class _StudySessionPageState extends State<StudySessionPage> {
  late final List<WordEntry> _queue;
  final Set<int> _completedIds = {};
  final math.Random _rng = math.Random();

  int _index = 0;
  bool _revealed = false;
  bool _autoSpeak = true;
  bool _justCheckedIn = false;

  // 4-choice quiz state
  List<String> _options = [];
  int _correctOptionIndex = 0;
  int? _selectedOptionIndex;
  bool _gaveUpCurrent = false;
  int _firstTryCorrect = 0;
  int _sessionGeneration = 0;

  @override
  void initState() {
    super.initState();
    _queue = List<WordEntry>.from(widget.words);
    if (_queue.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _prepareCurrentWord();
      });
    }
  }

  @override
  void dispose() {
    _sessionGeneration++;
    SpeechService.stop();
    super.dispose();
  }

  Future<void> _prepareCurrentWord() async {
    if (!mounted || _index >= _queue.length) return;
    final current = _queue[_index];
    final gen = ++_sessionGeneration;

    if (_autoSpeak) {
      SpeechService.speak(current.word);
    }

    final repo = context.read<AppRepository>();
    final distractors = await repo.fetchDistractorMeanings(
      excludeWordId: current.id,
      bookId: current.bookId,
      correctMeaning: current.meaning,
      count: 3,
    );
    if (!mounted || gen != _sessionGeneration) return;

    final opts = <String>[current.meaning, ...distractors];
    opts.shuffle(_rng);
    final correctIdx = opts.indexOf(current.meaning);

    setState(() {
      _options = opts;
      _correctOptionIndex = correctIdx < 0 ? 0 : correctIdx;
      _selectedOptionIndex = null;
      _gaveUpCurrent = false;
      _revealed = false;
    });
  }

  Future<void> _recordOutcome(WordEntry entry, RecallRating rating) async {
    final repo = context.read<AppRepository>();
    if (!_completedIds.contains(entry.id)) {
      final lit = await repo.recordWordResult(
        wordId: entry.id,
        rating: rating,
        isReview: widget.isReview,
      );
      if (lit) _justCheckedIn = true;
      _completedIds.add(entry.id);
    }

    // Re-queue forgotten words once inside this session for immediate reinforcement
    if (rating == RecallRating.forget &&
        _queue.where((w) => w.id == entry.id).length < 2) {
      _queue.add(entry);
    }
  }

  void _advanceToNext() {
    if (!mounted) return;
    if (_index + 1 < _queue.length) {
      setState(() {
        _index++;
        _revealed = false;
        _selectedOptionIndex = null;
        _gaveUpCurrent = false;
        _options = [];
      });
      _prepareCurrentWord();
    } else {
      HapticFeedback.mediumImpact();
      setState(() {
        _index = _queue.length;
      });
    }
  }

  Future<void> _handleRating(RecallRating rating) async {
    final current = _queue[_index];
    if (rating == RecallRating.know && !_completedIds.contains(current.id)) {
      _firstTryCorrect++;
    }
    await _recordOutcome(current, rating);
    _advanceToNext();
  }

  Future<void> _handleSelectQuizOption(int optionIdx) async {
    if (_selectedOptionIndex != null || _gaveUpCurrent) return;
    final current = _queue[_index];
    final isCorrect = optionIdx == _correctOptionIndex;
    final gen = _sessionGeneration;

    setState(() {
      _selectedOptionIndex = optionIdx;
      _revealed = true;
    });

    if (isCorrect) {
      HapticFeedback.lightImpact();
      if (!_completedIds.contains(current.id)) {
        _firstTryCorrect++;
      }
      await _recordOutcome(current, RecallRating.know);
      await Future<void>.delayed(const Duration(milliseconds: 620));
      if (!mounted || gen != _sessionGeneration) return;
      _advanceToNext();
    } else {
      HapticFeedback.heavyImpact();
      await _recordOutcome(current, RecallRating.forget);
    }
  }

  Future<void> _handleQuizGiveUp() async {
    if (_selectedOptionIndex != null || _gaveUpCurrent) return;
    HapticFeedback.mediumImpact();
    final current = _queue[_index];
    setState(() {
      _gaveUpCurrent = true;
      _revealed = true;
    });
    await _recordOutcome(current, RecallRating.vague);
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final finished = _index >= _queue.length;
    final isQuizMode = repo.studyQuizMode == StudyQuizMode.quiz;

    return Scaffold(
      body: LiquidAuroraBackground(
        accentHero: true,
        child: SafeArea(
          child: finished
              ? _buildFinishedView(context, isDark)
              : Column(
                  children: [
                    // Top bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Row(
                        children: [
                          LiquidGlassPill(
                            onTap: () => Navigator.pop(context),
                            padding: const EdgeInsets.all(9),
                            child: const Icon(Icons.arrow_back_ios_new_rounded,
                                size: 17),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${widget.title} · ${_index + 1}/${_queue.length}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: (_index + 1) / _queue.length,
                                    minHeight: 6,
                                    backgroundColor: isDark
                                        ? Colors.white.withOpacity(0.12)
                                        : Colors.white.withOpacity(0.7),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      isDark
                                          ? AppColors.primaryLight
                                          : AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Toggle between 4-choice Quiz and Flashcard mode
                          LiquidGlassPill(
                            onTap: () {
                              final next = isQuizMode
                                  ? StudyQuizMode.flashcard
                                  : StudyQuizMode.quiz;
                              repo.setStudyQuizMode(next);
                            },
                            tintColor: isQuizMode
                                ? AppColors.primary
                                : AppColors.accentAmber,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Text(
                              isQuizMode ? '选择题' : '闪卡',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isQuizMode
                                    ? (isDark
                                        ? AppColors.primaryLight
                                        : AppColors.primary)
                                    : AppColors.accentAmber,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          LiquidGlassPill(
                            onTap: () =>
                                setState(() => _autoSpeak = !_autoSpeak),
                            tintColor: _autoSpeak ? AppColors.primary : null,
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              _autoSpeak
                                  ? Icons.volume_up_rounded
                                  : Icons.volume_off_rounded,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Word card area
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 240),
                              transitionBuilder: (child, anim) =>
                                  FadeTransition(
                                opacity: anim,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0.04, 0),
                                    end: Offset.zero,
                                  ).animate(anim),
                                  child: child,
                                ),
                              ),
                              child: WordDetailCard(
                                key: ValueKey(
                                  'card_${_index}_${_queue[_index].id}',
                                ),
                                entry: _queue[_index],
                                revealed: _revealed,
                                isFavorite: repo.isFavorite(_queue[_index].id),
                                onToggleFavorite: () =>
                                    repo.toggleFavorite(_queue[_index].id),
                                onTapReveal: isQuizMode
                                    ? null
                                    : () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _revealed = true);
                                      },
                              ),
                            ),
                            if (isQuizMode) ...[
                              const SizedBox(height: 14),
                              _buildQuizOptions(isDark),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Bottom thumb-friendly action area
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                      child: isQuizMode
                          ? _buildQuizBottomAction(isDark)
                          : (_revealed
                              ? RecallButtons(onSelect: _handleRating)
                              : LiquidGlassButton(
                                  filled: true,
                                  tintColor: AppColors.primary,
                                  borderRadius: 22,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 16),
                                  onTap: () => setState(() => _revealed = true),
                                  child: const Center(
                                    child: Text(
                                      '查看释义与例句',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                )),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildQuizOptions(bool isDark) {
    if (_options.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
      );
    }

    const letters = ['A', 'B', 'C', 'D'];
    final answered = _selectedOptionIndex != null || _gaveUpCurrent;

    return Column(
      children: List.generate(_options.length, (i) {
        final isCorrect = i == _correctOptionIndex;
        final isChosen = i == _selectedOptionIndex;

        Color? tint;
        IconData? trailingIcon;
        Color? badgeColor;

        if (answered) {
          if (isCorrect) {
            tint = AppColors.know;
            trailingIcon = Icons.check_circle_rounded;
            badgeColor = AppColors.know;
          } else if (isChosen) {
            tint = AppColors.forget;
            trailingIcon = Icons.cancel_rounded;
            badgeColor = AppColors.forget;
          }
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: LiquidGlassButton(
            borderRadius: 20,
            tintColor: tint,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: answered ? null : () => _handleSelectQuizOption(i),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (badgeColor ?? AppColors.primary)
                        .withOpacity(isDark ? 0.24 : 0.13),
                  ),
                  child: Text(
                    letters[i % 4],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: badgeColor ??
                          (isDark ? AppColors.primaryLight : AppColors.primary),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _options[i],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight:
                          (answered && (isCorrect || isChosen))
                              ? FontWeight.w700
                              : FontWeight.w500,
                      height: 1.35,
                      color: isDark ? AppColors.darkText : AppColors.lightText,
                    ),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailingIcon, size: 22, color: badgeColor),
                ],
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildQuizBottomAction(bool isDark) {
    final answered = _selectedOptionIndex != null || _gaveUpCurrent;
    final answeredRight = _selectedOptionIndex == _correctOptionIndex;

    if (!answered) {
      return LiquidGlassButton(
        borderRadius: 20,
        tintColor: AppColors.vague,
        padding: const EdgeInsets.symmetric(vertical: 14),
        onTap: _handleQuizGiveUp,
        child: const Center(
          child: Text(
            '不太确定 · 直接看答案',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.vague,
            ),
          ),
        ),
      );
    }

    if (answeredRight) {
      return const SizedBox(
        height: 48,
        child: Center(
          child: Text(
            '✓ 回答正确，正在切换下一词…',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.know,
            ),
          ),
        ),
      );
    }

    return LiquidGlassButton(
      filled: true,
      tintColor: AppColors.primary,
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(vertical: 15),
      onTap: _advanceToNext,
      child: const Center(
        child: Text(
          '记住了，继续下一词 →',
          style: TextStyle(
            color: Colors.white,
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildFinishedView(BuildContext context, bool isDark) {
    final total = _completedIds.isEmpty ? 1 : _completedIds.length;
    final acc = ((_firstTryCorrect / total) * 100).round();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: LiquidGlassSurface(
          borderRadius: 32,
          tintColor: AppColors.know,
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.know.withOpacity(0.18),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 38,
                  color: AppColors.know,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.isReview ? '本轮复习已完成！' : '本组新词已完成！',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _justCheckedIn
                    ? '太棒了，今日学习打卡已自动点亮！本轮首答正确率 $acc%。'
                    : '本轮共巩固 ${_completedIds.length} 个单词（首答正确率 $acc%），答错和模糊的词明天会再次巩固。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: isDark ? AppColors.darkSubText : AppColors.lightSubText,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: LiquidGlassButton(
                  filled: true,
                  tintColor: AppColors.primary,
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  onTap: () => Navigator.pop(context),
                  child: const Center(
                    child: Text(
                      '返回今日计划',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
