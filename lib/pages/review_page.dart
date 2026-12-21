import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../data/app_repository.dart';
import '../widgets/liquid_glass.dart';
import 'study_page.dart';

class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key, this.onJumpToStudy, this.showBackButton = false});

  final VoidCallback? onJumpToStudy;
  final bool showBackButton;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;
    final hasDue = repo.dueReviewCount > 0;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 112),
        children: [
          LiquidGlassHeader(
            title: '单词复习',
            subtitle: '${repo.currentBook.name} · 按艾宾浩斯记忆曲线安排',
            leading: showBackButton
                ? LiquidGlassPill(
                    onTap: () => Navigator.pop(context),
                    padding: const EdgeInsets.all(9),
                    child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17),
                  )
                : null,
          ),
          const SizedBox(height: 8),

          // Main Liquid Glass Review Hero Card
          LiquidGlassSurface(
            borderRadius: 30,
            blur: 24,
            tintColor: hasDue ? AppColors.accentAmber : AppColors.know,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (hasDue ? AppColors.accentAmber : AppColors.know)
                        .withOpacity(isDark ? 0.24 : 0.16),
                  ),
                  child: Icon(
                    hasDue
                        ? Icons.auto_awesome_rounded
                        : Icons.verified_rounded,
                    size: 32,
                    color: hasDue ? AppColors.accentAmber : AppColors.know,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  hasDue ? '${repo.dueReviewCount} 个待复习单词' : '今日复习已完成',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasDue
                      ? '今天已经复习了 ${repo.todayReviewed} 词，趁热巩固记忆更牢固。'
                      : '今天没有待复习的单词，可以去学习一组新词。',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, height: 1.5, color: subColor),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: LiquidGlassButton(
                    filled: true,
                    tintColor: hasDue ? AppColors.primary : AppColors.know,
                    borderRadius: 20,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    onTap: () async {
                      if (!hasDue) {
                        onJumpToStudy?.call();
                        return;
                      }
                      final words = await repo.fetchDueReviewWords();
                      if (!context.mounted) return;
                      if (words.isEmpty) return;
                      await Navigator.of(context).push(
                        LiquidPageRoute(
                          builder: (_) => StudySessionPage(
                            title: '今日复习',
                            words: words,
                            isReview: true,
                          ),
                        ),
                      );
                    },
                    child: Center(
                      child: Text(
                        hasDue ? '开始今日复习' : '去学习新词',
                        style: const TextStyle(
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
          const SizedBox(height: 16),

          // Memory Curve Explanation Card
          LiquidGlassSurface(
            borderRadius: 24,
            blur: 18,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '记忆曲线规则',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                _RuleRow(
                  color: AppColors.know,
                  title: '认识',
                  desc: '自动拉长复习间隔（1 → 2 → 4 → 7 → 15 → 30 天）',
                ),
                const SizedBox(height: 10),
                _RuleRow(
                  color: AppColors.vague,
                  title: '模糊',
                  desc: '明天再次安排复习，强化印象',
                ),
                const SizedBox(height: 10),
                _RuleRow(
                  color: AppColors.forget,
                  title: '不认识',
                  desc: '本轮末尾重现巩固，并重新从短间隔开始复习',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.color,
    required this.title,
    required this.desc,
  });

  final Color color;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 5),
          width: 9,
          height: 9,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                fontFamily: AppTheme.fontSans,
                color: isDark ? AppColors.darkSubText : AppColors.lightSubText,
              ),
              children: [
                TextSpan(
                  text: '$title：',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.darkText : AppColors.lightText,
                  ),
                ),
                TextSpan(text: desc),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
