import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../data/app_repository.dart';
import '../models.dart';
import '../services/speech_service.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/word_detail_card.dart';

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key, this.showBackButton = false});

  final bool showBackButton;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final favorites = repo.favoriteWords;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          LiquidGlassHeader(
            title: '我的收藏',
            subtitle: favorites.isEmpty ? '重点难词可以加入这里随时巩固' : '共收藏 ${favorites.length} 个单词',
            leading: showBackButton
                ? LiquidGlassPill(
                    onTap: () => Navigator.pop(context),
                    padding: const EdgeInsets.all(9),
                    child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17),
                  )
                : null,
          ),
          Expanded(
            child: favorites.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 0, 28, 96),
                      child: LiquidGlassSurface(
                        borderRadius: 28,
                        blur: 20,
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star_outline_rounded,
                              size: 46,
                              color: AppColors.accentAmber.withOpacity(0.8),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              '还没有收藏的单词',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '在背词或查词时点击右上角星标，即可收集难词到这里。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: subColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 112),
                    itemCount: favorites.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final word = favorites[index];
                      return _FavoriteTile(
                        entry: word,
                        onTap: () => showWordPreviewSheet(context, word),
                        onRemove: () async {
                          await repo.toggleFavorite(word.id);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text('已取消收藏 ${word.word}'),
                                duration: const Duration(milliseconds: 1200),
                              ),
                            );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({
    required this.entry,
    required this.onTap,
    required this.onRemove,
  });

  final WordEntry entry;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    return GestureDetector(
      onTap: onTap,
      child: LiquidGlassSurface(
        borderRadius: 22,
        enableBlur: false, // Keep long scroll lists silky 120fps on Android
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.word,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (entry.phonetic.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            entry.phonetic,
                            style: AppTheme.phoneticStyle(context, fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    entry.meaning,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: subColor),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => SpeechService.speak(entry.word),
              icon: Icon(
                Icons.volume_up_rounded,
                size: 20,
                color: isDark ? AppColors.primaryLight : AppColors.primary,
              ),
              tooltip: '朗读单词',
            ),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(
                Icons.star_rounded,
                size: 21,
                color: AppColors.accentAmber,
              ),
              tooltip: '取消收藏',
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable Liquid Glass modal sheet to preview any word in detail.
Future<void> showWordPreviewSheet(BuildContext context, WordEntry entry) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Consumer<AppRepository>(
      builder: (ctx, repo, _) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
        child: WordDetailCard(
          entry: entry,
          revealed: true,
          isFavorite: repo.isFavorite(entry.id),
          onToggleFavorite: () => repo.toggleFavorite(entry.id),
        ),
      ),
    ),
  );
}
