import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../data/app_repository.dart';
import '../models.dart';
import '../services/speech_service.dart';
import '../widgets/liquid_glass.dart';
import 'favorites_page.dart';
import 'hacker_console_page.dart';

class WordSearchPage extends StatefulWidget {
  const WordSearchPage({super.key});

  @override
  State<WordSearchPage> createState() => _WordSearchPageState();
}

class _WordSearchPageState extends State<WordSearchPage> {
  static const Set<String> _secretCommands = {
    '/hack',
    'sudo root',
    '#0x1337',
  };

  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  List<WordEntry> _results = [];
  bool _currentBookOnly = false;
  bool _searching = false;
  bool _secretMatched = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  bool _isSecretCommand(String value) =>
      _secretCommands.contains(value.trim().toLowerCase());

  Future<void> _openHackerConsole() async {
    HapticFeedback.heavyImpact();
    _controller.clear();
    setState(() {
      _results = [];
      _secretMatched = false;
    });
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HackerConsolePage()),
    );
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final matched = _isSecretCommand(value);
    if (matched != _secretMatched) {
      setState(() => _secretMatched = matched);
    }
    if (matched) {
      HapticFeedback.lightImpact();
      setState(() {
        _results = [];
        _searching = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 180), () async {
      final repo = context.read<AppRepository>();
      if (value.trim().isEmpty) {
        if (mounted) setState(() => _results = []);
        return;
      }
      setState(() => _searching = true);
      final list = await repo.searchWords(
        value,
        currentBookOnly: _currentBookOnly,
      );
      if (mounted) {
        setState(() {
          _results = list;
          _searching = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    return Scaffold(
      body: LiquidAuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    LiquidGlassPill(
                      onTap: () => Navigator.pop(context),
                      padding: const EdgeInsets.all(10),
                      child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LiquidGlassSurface(
                        borderRadius: 22,
                        blur: 18,
                        elevated: false,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: TextField(
                          controller: _controller,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: _onQueryChanged,
                          onSubmitted: (val) {
                            if (_isSecretCommand(val)) {
                              _openHackerConsole();
                            }
                          },
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: '输入英文单词或中文释义',
                            hintStyle: TextStyle(color: subColor, fontSize: 14),
                            icon: Icon(
                              _secretMatched
                                  ? Icons.terminal_rounded
                                  : Icons.search_rounded,
                              color: _secretMatched
                                  ? const Color(0xFF00C853)
                                  : subColor,
                              size: 20,
                            ),
                            suffixIcon: _secretMatched
                                ? GestureDetector(
                                    onTap: _openHackerConsole,
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 7,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        color: const Color(0xFF04140A),
                                        border: Border.all(
                                          color: const Color(0xFF00FF66),
                                        ),
                                      ),
                                      child: const Text(
                                        '>_ EXEC',
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF00FF66),
                                        ),
                                      ),
                                    ),
                                  )
                                : (_controller.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close_rounded,
                                            size: 18),
                                        onPressed: () {
                                          _controller.clear();
                                          setState(() {
                                            _results = [];
                                            _secretMatched = false;
                                          });
                                        },
                                      )
                                    : null),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
                child: Row(
                  children: [
                    LiquidGlassPill(
                      onTap: () {
                        setState(() => _currentBookOnly = !_currentBookOnly);
                        _onQueryChanged(_controller.text);
                      },
                      tintColor: _currentBookOnly ? AppColors.primary : null,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Text(
                        _currentBookOnly
                            ? '范围：仅 ${repo.currentBook.name}'
                            : '范围：全部词库（高中 / 四级 / 考研）',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Spacer(),
                    if (_results.isNotEmpty)
                      Text(
                        '共 ${_results.length} 条',
                        style: TextStyle(fontSize: 12, color: subColor),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: _searching
                    ? const Center(child: CircularProgressIndicator())
                    : _controller.text.trim().isEmpty
                        ? Center(
                            child: Text(
                              '支持中英文模糊查词，点击结果查看完整例句',
                              style: TextStyle(fontSize: 13.5, color: subColor),
                            ),
                          )
                        : _results.isEmpty
                            ? Center(
                                child: Text(
                                  '没有找到匹配的单词',
                                  style: TextStyle(fontSize: 14, color: subColor),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                itemCount: _results.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, idx) {
                                  final w = _results[idx];
                                  return GestureDetector(
                                    onTap: () => showWordPreviewSheet(context, w),
                                    child: LiquidGlassSurface(
                                      borderRadius: 20,
                                      enableBlur: false,
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        12,
                                        10,
                                        12,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        w.word,
                                                        style: const TextStyle(
                                                          fontSize: 16.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                    if (w.phonetic.isNotEmpty) ...[
                                                      const SizedBox(width: 8),
                                                      Flexible(
                                                        child: Text(
                                                          w.phonetic,
                                                          style: AppTheme
                                                              .phoneticStyle(
                                                            context,
                                                            fontSize: 12.5,
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  w.meaning,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: subColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () =>
                                                SpeechService.speak(w.word),
                                            icon: Icon(
                                              Icons.volume_up_rounded,
                                              size: 20,
                                              color: isDark
                                                  ? AppColors.primaryLight
                                                  : AppColors.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
