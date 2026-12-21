import 'dart:convert';
import 'package:flutter/services.dart';
import '../models.dart';

class SeedLoader {
  static const List<WordBookMeta> books = [
    WordBookMeta(
      id: 'cet4',
      name: '四级单词',
      description: '大学英语四级核心词汇',
      assetPath: 'assets/words/cet4.json',
    ),
    WordBookMeta(
      id: 'high_school',
      name: '高中单词',
      description: '高中英语必备完整词库',
      assetPath: 'assets/words/high_school.json',
    ),
    WordBookMeta(
      id: 'kaoyan',
      name: '考研单词',
      description: '考研英语大纲完整词库',
      assetPath: 'assets/words/kaoyan.json',
    ),
  ];

  static Future<List<Map<String, dynamic>>> loadBookWords(
    WordBookMeta book,
  ) async {
    final raw = await rootBundle.loadString(book.assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = decoded['words'] as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }
}
