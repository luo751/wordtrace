import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models.dart';
import '../services/speech_service.dart';
import 'liquid_glass.dart';

/// Liquid Glass word card with IPA phonetic pill, smooth reveal transition,
/// and target-word highlighting inside example sentences.
class WordDetailCard extends StatelessWidget {
  const WordDetailCard({
    super.key,
    required this.entry,
    required this.revealed,
    required this.isFavorite,
    required this.onToggleFavorite,
    this.onTapReveal,
  });

  final WordEntry entry;
  final bool revealed;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onTapReveal;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subTextColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    return LiquidGlassSurface(
      borderRadius: 28,
      blur: 22,
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: LiquidGlassPill(
                  onTap: () => SpeechService.speak(entry.word),
                  tintColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.volume_up_rounded,
                        size: 16,
                        color: isDark ? AppColors.primaryLight : AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          entry.phonetic.isNotEmpty ? entry.phonetic : '朗读单词',
                          style: AppTheme.phoneticStyle(context, fontSize: 13.5),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _ImportanceBadge(
                level: entry.importanceLevel,
                label: entry.importanceLabel,
              ),
              const SizedBox(width: 6),
              LiquidGlassPill(
                onTap: onToggleFavorite,
                tintColor: isFavorite ? AppColors.accentAmber : null,
                padding: const EdgeInsets.all(9),
                child: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 20,
                  color: isFavorite ? AppColors.accentAmber : subTextColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: () => SpeechService.speak(entry.word),
            child: Text(
              entry.word,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: entry.word.length > 14 ? 30 : 38,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                height: 1.15,
                color: isDark ? AppColors.darkText : AppColors.lightText,
              ),
            ),
          ),
          const SizedBox(height: 22),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.06),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: revealed
                  ? _RevealedSection(
                      key: ValueKey('rev_${entry.id}'),
                      entry: entry,
                    )
                  : _HiddenPrompt(
                      key: ValueKey('hid_${entry.id}'),
                      onTap: onTapReveal,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HiddenPrompt extends StatelessWidget {
  const _HiddenPrompt({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: isDark
              ? Colors.white.withOpacity(0.05)
              : AppColors.primary.withOpacity(0.05),
          border: Border.all(
            color: isDark
                ? Colors.white.withOpacity(0.10)
                : AppColors.primary.withOpacity(0.12),
          ),
        ),
        child: Column(
          children: [
            Icon(
              Icons.visibility_outlined,
              size: 26,
              color: isDark ? AppColors.primaryLight : AppColors.primary,
            ),
            const SizedBox(height: 8),
            Text(
              '轻触查看中文释义与例句',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: isDark ? AppColors.darkSubText : AppColors.lightSubText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RevealedSection extends StatelessWidget {
  const _RevealedSection({super.key, required this.entry});

  final WordEntry entry;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(
          height: 1,
          color: isDark
              ? Colors.white.withOpacity(0.10)
              : const Color(0xFFCBD5E1).withOpacity(0.6),
        ),
        const SizedBox(height: 18),
        Text(
          entry.meaning,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            height: 1.45,
            color: isDark ? AppColors.darkText : AppColors.lightText,
          ),
        ),
        if (entry.example.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: isDark
                  ? Colors.white.withOpacity(0.05)
                  : const Color(0xFFF1F7FF).withOpacity(0.85),
              border: Border.all(
                color: isDark
                    ? Colors.white.withOpacity(0.08)
                    : Colors.white.withOpacity(0.9),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '例句',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.primaryLight : AppColors.primary,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => SpeechService.speak(entry.example, rate: 0.88),
                      child: Icon(
                        Icons.volume_up_outlined,
                        size: 16,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _HighlightedExampleText(
                  sentence: entry.example,
                  targetWord: entry.word,
                ),
                if (entry.exampleCn.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    entry.exampleCn,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: subColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _HighlightedExampleText extends StatelessWidget {
  const _HighlightedExampleText({
    required this.sentence,
    required this.targetWord,
  });

  final String sentence;
  final String targetWord;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseStyle = TextStyle(
      fontSize: 14.5,
      height: 1.5,
      color: isDark ? AppColors.darkText : AppColors.lightText,
    );
    final highlightColor = isDark ? AppColors.primaryLight : AppColors.primary;

    final stem = targetWord.length > 4
        ? targetWord.substring(0, targetWord.length - 1)
        : targetWord;
    final pattern = RegExp(
      r'\b' + RegExp.escape(stem) + r'[a-zA-Z]*\b',
      caseSensitive: false,
    );
    final matches = pattern.allMatches(sentence).toList();
    if (matches.isEmpty) {
      return Text(sentence, style: baseStyle);
    }

    final spans = <TextSpan>[];
    int lastEnd = 0;
    for (final m in matches) {
      if (m.start > lastEnd) {
        spans.add(TextSpan(text: sentence.substring(lastEnd, m.start)));
      }
      spans.add(
        TextSpan(
          text: sentence.substring(m.start, m.end),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: highlightColor,
            backgroundColor: highlightColor.withOpacity(isDark ? 0.16 : 0.10),
          ),
        ),
      );
      lastEnd = m.end;
    }
    if (lastEnd < sentence.length) {
      spans.add(TextSpan(text: sentence.substring(lastEnd)));
    }

    return RichText(
      text: TextSpan(style: baseStyle, children: spans),
    );
  }
}

class _ImportanceBadge extends StatelessWidget {
  const _ImportanceBadge({required this.level, required this.label});

  final int level;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = switch (level) {
      3 => AppColors.accentAmber,
      2 => isDark ? AppColors.primaryLight : AppColors.primary,
      _ => isDark ? AppColors.darkSubText : AppColors.lightSubText,
    };
    final stars = '★' * level;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withOpacity(isDark ? 0.20 : 0.12),
        border: Border.all(color: color.withOpacity(0.32), width: 0.9),
      ),
      child: Text(
        '$stars $label',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
