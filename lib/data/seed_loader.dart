import 'dart:convert';
import 'package:flutter/services.dart';
import '../models.dart';

class SeedLoader {
  static const List<WordBookMeta> books = [
    WordBookMeta(
      id: 'cet4',
      name: '四级高频',
      description: '大学英语四级核心精炼（3500词）',
      assetPath: 'assets/words/cet4.json',
    ),
    WordBookMeta(
      id: 'cet6',
      name: '六级高频',
      description: '大学英语六级高阶精炼（3500词）',
      assetPath: 'assets/words/cet6.json',
    ),
    WordBookMeta(
      id: 'kaoyan',
      name: '考研核心',
      description: '考研英语大纲核心精炼（3800词）',
      assetPath: 'assets/words/kaoyan.json',
    ),
    WordBookMeta(
      id: 'high_school',
      name: '高中核心',
      description: '高中高考核心精炼（3200词）',
      assetPath: 'assets/words/high_school.json',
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
