import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../data/app_repository.dart';
import '../models.dart';
import '../services/speech_service.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/recall_buttons.dart';
import '../widgets/word_detail_card.dart';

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
