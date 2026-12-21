import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_repository.dart';
import '../models.dart';

class HackerConsolePage extends StatefulWidget {
  const HackerConsolePage({super.key});

  @override
  State<HackerConsolePage> createState() => _HackerConsolePageState();
}

class _HackerConsolePageState extends State<HackerConsolePage>
    with SingleTickerProviderStateMixin {
  static const Color _bg = Color(0xFF040A06);
  static const Color _panel = Color(0xCC07150C);
  static const Color _neon = Color(0xFF00FF66);
  static const Color _cyan = Color(0xFF00F0FF);
  static const Color _amber = Color(0xFFFFB000);
  static const Color _danger = Color(0xFFFF3355);

  late final AnimationController _rainCtrl;

  // Today stats controllers
  late final TextEditingController _studiedCtrl;
  late final TextEditingController _reviewedCtrl;
  late final TextEditingController _goalCtrl;
  late final TextEditingController _todayNoteCtrl;

  // Streak & specific date controllers
  late final TextEditingController _streakCtrl;
  late final TextEditingController _customDateCtrl;
  late final TextEditingController _customDateStudiedCtrl;
  late final TextEditingController _customDateReviewedCtrl;
  late final TextEditingController _customDateNoteCtrl;
  bool _customDateCheckedIn = true;

  // Single word & custom word controllers
  late final TextEditingController _targetWordCtrl;
  late final TextEditingController _newWordCtrl;
  late final TextEditingController _newPhoneticCtrl;
  late final TextEditingController _newMeaningCtrl;
  late final TextEditingController _newExampleCtrl;
  late final TextEditingController _newExampleCnCtrl;

  bool _todayCheckedIn = false;
  Map<String, int> _tableCounts = {};
  final List<String> _logs = [];

  @override
  void initState() {
    super.initState();
    _rainCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();

    final repo = context.read<AppRepository>();
    final todayKey = formatDateKey(DateTime.now());
    final todayRec = repo.recordsByDate[todayKey];

    _studiedCtrl = TextEditingController(text: '${repo.todayStudied}');
    _reviewedCtrl = TextEditingController(text: '${repo.todayReviewed}');
    _goalCtrl = TextEditingController(text: '${repo.dailyGoal}');
    _todayNoteCtrl = TextEditingController(text: todayRec?.note ?? '');
    _todayCheckedIn = repo.todayCheckedIn;

    _streakCtrl = TextEditingController(text: '30');
    _customDateCtrl = TextEditingController(
      text: formatDateKey(DateTime.now().subtract(const Duration(days: 1))),
    );
    _customDateStudiedCtrl = TextEditingController(text: '25');
    _customDateReviewedCtrl = TextEditingController(text: '15');
    _customDateNoteCtrl = TextEditingController(text: '后台补录');

    _targetWordCtrl = TextEditingController();
    _newWordCtrl = TextEditingController();
    _newPhoneticCtrl = TextEditingController();
    _newMeaningCtrl = TextEditingController();
    _newExampleCtrl = TextEditingController();
    _newExampleCnCtrl = TextEditingController();

    _appendLog('系统启动 // 已挂载本地数据库「词迹」');
    _appendLog('权限校验 // 最高管理员控制模式已激活 [正常]');
    _refreshStats();
  }

  @override
  void dispose() {
    _rainCtrl.dispose();
    _studiedCtrl.dispose();
    _reviewedCtrl.dispose();
    _goalCtrl.dispose();
    _todayNoteCtrl.dispose();
    _streakCtrl.dispose();
    _customDateCtrl.dispose();
    _customDateStudiedCtrl.dispose();
    _customDateReviewedCtrl.dispose();
    _customDateNoteCtrl.dispose();
    _targetWordCtrl.dispose();
    _newWordCtrl.dispose();
    _newPhoneticCtrl.dispose();
    _newMeaningCtrl.dispose();
    _newExampleCtrl.dispose();
    _newExampleCnCtrl.dispose();
    super.dispose();
  }

  void _appendLog(String msg) {
    final now = DateTime.now();
    final ts =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    setState(() {
      _logs.insert(0, '[$ts] > $msg');
      if (_logs.length > 40) _logs.removeLast();
    });
  }

  Future<void> _refreshStats() async {
    final repo = context.read<AppRepository>();
    final counts = await repo.getDbTableCounts();
    if (!mounted) return;
    final todayKey = formatDateKey(DateTime.now());
    setState(() {
      _tableCounts = counts;
      _studiedCtrl.text = '${repo.todayStudied}';
      _reviewedCtrl.text = '${repo.todayReviewed}';
      _goalCtrl.text = '${repo.dailyGoal}';
      _todayNoteCtrl.text = repo.recordsByDate[todayKey]?.note ?? '';
      _todayCheckedIn = repo.todayCheckedIn;
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();

    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _bg,
        colorScheme: const ColorScheme.dark(
          primary: _neon,
          secondary: _cyan,
          surface: _panel,
        ),
      ),
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _rainCtrl,
                  builder: (_, __) => CustomPaint(
                    painter: _MatrixRainPainter(progress: _rainCtrl.value),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  _buildHeader(context, repo),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                      children: [
                        _buildTelemetryCard(repo),
                        const SizedBox(height: 12),
                        _buildQuickEnvCard(repo),
                        const SizedBox(height: 12),
                        _buildTodayOverrideCard(repo),
                        const SizedBox(height: 12),
                        _buildStreakAndDateCard(repo),
                        const SizedBox(height: 12),
                        _buildBookAndCurveCard(repo),
                        const SizedBox(height: 12),
                        _buildSingleWordCard(repo),
                        const SizedBox(height: 12),
                        _buildCustomWordCard(repo),
                        const SizedBox(height: 12),
                        _buildFavoritesAndDangerCard(repo),
                      ],
                    ),
                  ),
                  _buildTerminalLogBox(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppRepository repo) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: _bg.withOpacity(0.88),
        border: Border(
          bottom: BorderSide(color: _neon.withOpacity(0.35), width: 1),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.pop(context);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _neon.withOpacity(0.6)),
                color: _neon.withOpacity(0.10),
              ),
              child: const Text(
                '退出后台',
                style: TextStyle(
                  color: _neon,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '词迹 · 黑客控制后台',
                  style: TextStyle(
                    color: _neon,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '本地数据库直连 · 所有修改立即全局生效',
                  style: TextStyle(color: _cyan, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              color: _neon.withOpacity(0.15),
              border: Border.all(color: _neon.withOpacity(0.5)),
            ),
            child: Text(
              repo.currentBook.name,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _neon,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryCard(AppRepository repo) {
    final pct = (repo.bookProgress * 100).toStringAsFixed(1);
    return _HackerPanel(
      title: '00 // 实时数据库监控',
      accent: _cyan,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _TelemetryChip('总词库', '${_tableCounts['words'] ?? 0} 词', _cyan),
          _TelemetryChip(
            '当前词书',
            '${repo.bookLearnedWords}/${repo.bookTotalWords} ($pct%)',
            _neon,
          ),
          _TelemetryChip('今日新学', '${repo.todayStudied} 词', _neon),
          _TelemetryChip('今日复习', '${repo.todayReviewed} 词', _cyan),
          _TelemetryChip('待复习', '${repo.dueReviewCount} 词', _amber),
          _TelemetryChip('连续打卡', '${repo.streakDays} 天', _neon),
          _TelemetryChip('累计打卡', '${repo.totalCheckinDays} 天', _cyan),
          _TelemetryChip('收藏夹', '${_tableCounts['favorites'] ?? 0} 词', _amber),
        ],
      ),
    );
  }

  Widget _buildQuickEnvCard(AppRepository repo) {
    return _HackerPanel(
      title: '01 // 词书与界面主题切换',
      accent: _neon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('当前词书：', style: TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: repo.allBooks.map((book) {
              final active = book.id == repo.currentBookId;
              return _HackerActionButton(
                label: active ? '✓ ${book.name}' : book.name,
                color: active ? _neon : _cyan,
                onTap: () async {
                  await repo.setCurrentBook(book.id);
                  await _refreshStats();
                  _appendLog('切换当前词书 -> 「${book.name}」 [完成]');
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          const Text('界面主题模式：', style: TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              (ThemeMode.system, '跟随系统'),
              (ThemeMode.light, '液态浅色'),
              (ThemeMode.dark, '护眼深色'),
            ].map((pair) {
              final active = repo.themeMode == pair.$1;
              return _HackerActionButton(
                label: active ? '✓ ${pair.$2}' : pair.$2,
                color: active ? _neon : _amber,
                onTap: () async {
                  await repo.setThemeMode(pair.$1);
                  _appendLog('切换全局主题 -> ${pair.$2} [完成]');
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayOverrideCard(AppRepository repo) {
    return _HackerPanel(
      title: '02 // 今日学习数据篡改',
      accent: _neon,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _HackerInput(controller: _studiedCtrl, label: '今日新学词数', isNumber: true)),
              const SizedBox(width: 8),
              Expanded(child: _HackerInput(controller: _reviewedCtrl, label: '今日复习词数', isNumber: true)),
              const SizedBox(width: 8),
              Expanded(child: _HackerInput(controller: _goalCtrl, label: '每日新词目标', isNumber: true)),
            ],
          ),
          const SizedBox(height: 10),
          _HackerInput(controller: _todayNoteCtrl, label: '今日打卡心得备注'),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('强制点亮今日打卡：', style: TextStyle(fontSize: 12.5, color: _neon)),
              Switch(
                value: _todayCheckedIn,
                activeColor: _neon,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() => _todayCheckedIn = v);
                },
              ),
              const Spacer(),
              _HackerActionButton(
                label: '立即写入今日数据',
                color: _neon,
                onTap: () async {
                  final s = int.tryParse(_studiedCtrl.text) ?? 0;
                  final r = int.tryParse(_reviewedCtrl.text) ?? 0;
                  final g = int.tryParse(_goalCtrl.text) ?? 20;
                  await repo.hackSetTodayStats(
                    studied: s,
                    reviewed: r,
                    dailyGoal: g,
                    checkedIn: _todayCheckedIn,
                    note: _todayNoteCtrl.text,
                  );
                  await _refreshStats();
                  _appendLog('已篡改今日数据：新学 $s / 复习 $r / 目标 $g / 打卡=${_todayCheckedIn ? "已点亮" : "未点亮"}');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStreakAndDateCard(AppRepository repo) {
    return _HackerPanel(
      title: '03 // 连续打卡时间机器 & 任意日期补录',
      accent: _amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('一键注入连续打卡天数（截止到今天）：', style: TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [7, 30, 100, 365].map((days) {
              return _HackerActionButton(
                label: '连续 $days 天',
                color: _amber,
                onTap: () async {
                  await repo.hackInjectStreak(days);
                  await _refreshStats();
                  _appendLog('已注入连续 $days 天打卡记录 [写入成功]');
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _HackerInput(
                  controller: _streakCtrl,
                  label: '自定义连续打卡天数 (1~3650)',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 10),
              _HackerActionButton(
                label: '执行注入',
                color: _neon,
                onTap: () async {
                  final d = int.tryParse(_streakCtrl.text) ?? 7;
                  await repo.hackInjectStreak(d);
                  await _refreshStats();
                  _appendLog('已注入自定义连续 $d 天打卡记录 [写入成功]');
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: _amber.withOpacity(0.25), height: 1),
          const SizedBox(height: 12),
          const Text('任意指定日期精准修改：', style: TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _HackerInput(controller: _customDateCtrl, label: '日期 (如 2026-12-20)'),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _HackerInput(controller: _customDateStudiedCtrl, label: '新学', isNumber: true),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _HackerInput(controller: _customDateReviewedCtrl, label: '复习', isNumber: true),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _HackerInput(controller: _customDateNoteCtrl, label: '该日期备注'),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('点亮该日：', style: TextStyle(fontSize: 12, color: _amber)),
              Switch(
                value: _customDateCheckedIn,
                activeColor: _amber,
                onChanged: (v) => setState(() => _customDateCheckedIn = v),
              ),
              const Spacer(),
              _HackerActionButton(
                label: '删除该日',
                color: _danger,
                onTap: () async {
                  final key = _customDateCtrl.text.trim();
                  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(key)) {
                    _appendLog('错误：日期格式须为 YYYY-MM-DD（例如 2026-12-20）');
                    return;
                  }
                  await repo.hackDeleteDailyRecord(key);
                  await _refreshStats();
                  _appendLog('已删除 $key 的打卡记录');
                },
              ),
              const SizedBox(width: 8),
              _HackerActionButton(
                label: '写入该日',
                color: _amber,
                onTap: () async {
                  final key = _customDateCtrl.text.trim();
                  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(key)) {
                    _appendLog('错误：日期格式须为 YYYY-MM-DD（例如 2026-12-20）');
                    return;
                  }
                  await repo.saveDailyRecord(
                    dateKey: key,
                    studiedCount: int.tryParse(_customDateStudiedCtrl.text) ?? 0,
                    reviewedCount: int.tryParse(_customDateReviewedCtrl.text) ?? 0,
                    checkedIn: _customDateCheckedIn,
                    note: _customDateNoteCtrl.text,
                  );
                  await _refreshStats();
                  _appendLog('已写入 $key 打卡数据 [成功]');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBookAndCurveCard(AppRepository repo) {
    return _HackerPanel(
      title: '04 // 词书进度与记忆曲线操控（${repo.currentBook.name}）',
      accent: _cyan,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _HackerActionButton(
            label: '+20 已学词',
            color: _cyan,
            onTap: () async {
              final n = await repo.hackBoostBookProgress(20);
              await _refreshStats();
              _appendLog('当前词书已推进 +$n 词');
            },
          ),
          _HackerActionButton(
            label: '+100 已学词',
            color: _cyan,
            onTap: () async {
              final n = await repo.hackBoostBookProgress(100);
              await _refreshStats();
              _appendLog('当前词书已推进 +$n 词');
            },
          ),
          _HackerActionButton(
            label: '+500 已学词',
            color: _cyan,
            onTap: () async {
              final n = await repo.hackBoostBookProgress(500);
              await _refreshStats();
              _appendLog('当前词书已推进 +$n 词');
            },
          ),
          _HackerActionButton(
            label: '100% 通关当前词书',
            color: _neon,
            onTap: () async {
              final n = await repo.hackBoostBookProgress(-1);
              await _refreshStats();
              _appendLog('当前词书全部标记已学（新增 $n 词）');
            },
          ),
          _HackerActionButton(
            label: '生成 30 个待复习',
            color: _amber,
            onTap: () async {
              final n = await repo.hackForceDueReviews(limit: 30);
              await _refreshStats();
              _appendLog('已强制将 $n 个已学词设为今日待复习');
            },
          ),
          _HackerActionButton(
            label: '清空今日待复习',
            color: _neon,
            onTap: () async {
              final n = await repo.hackClearDueReviews();
              await _refreshStats();
              _appendLog('已将 $n 个今日待复习单词顺延 30 天');
            },
          ),
          _HackerActionButton(
            label: '全部设为已掌握(阶段5)',
            color: _neon,
            onTap: () async {
              final n = await repo.hackSetCurrentBookStage(5, daysOffset: 30);
              await _refreshStats();
              _appendLog('已将当前词书 $n 个单词提升至最高记忆阶段');
            },
          ),
          _HackerActionButton(
            label: '全部重置为短间隔(阶段0)',
            color: _amber,
            onTap: () async {
              final n = await repo.hackSetCurrentBookStage(0, daysOffset: 1);
              await _refreshStats();
              _appendLog('已将当前词书 $n 个单词重置为阶段 0（明天复习）');
            },
          ),
          _HackerActionButton(
            label: '清空当前词书进度',
            color: _danger,
            onTap: () async {
              final n = await repo.hackResetCurrentBookProgress();
              await _refreshStats();
              _appendLog('已清空「${repo.currentBook.name}」的 $n 条学习进度');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSingleWordCard(AppRepository repo) {
    return _HackerPanel(
      title: '05 // 单个单词状态精确操控',
      accent: _neon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HackerInput(
            controller: _targetWordCtrl,
            label: '输入准确英文单词（如 abandon）',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HackerActionButton(
                label: '设为已掌握',
                color: _neon,
                onTap: () => _applySingleWord(repo, 'mastered', '已掌握'),
              ),
              _HackerActionButton(
                label: '设为今日待复习',
                color: _amber,
                onTap: () => _applySingleWord(repo, 'due', '今日待复习'),
              ),
              _HackerActionButton(
                label: '重置为未学',
                color: _danger,
                onTap: () => _applySingleWord(repo, 'unlearned', '未学'),
              ),
              _HackerActionButton(
                label: '加入/移出收藏',
                color: _cyan,
                onTap: () async {
                  final w = _targetWordCtrl.text.trim();
                  if (w.isEmpty) {
                    _appendLog('提示：请先输入英文单词');
                    return;
                  }
                  final entry = await repo.hackFindExactWord(w);
                  if (entry == null) {
                    _appendLog('未在词库中找到单词「$w」');
                    return;
                  }
                  final wasFav = repo.isFavorite(entry.id);
                  await repo.toggleFavorite(entry.id);
                  await _refreshStats();
                  _appendLog('单词「${entry.word}」已${wasFav ? "移出" : "加入"}收藏夹');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _applySingleWord(
    AppRepository repo,
    String mode,
    String modeCn,
  ) async {
    final w = _targetWordCtrl.text.trim();
    if (w.isEmpty) {
      _appendLog('提示：请先输入英文单词');
      return;
    }
    final ok = await repo.hackSetSingleWordState(w, mode);
    await _refreshStats();
    if (ok) {
      _appendLog('单词「$w」状态已修改为：$modeCn');
    } else {
      _appendLog('未在词库中找到单词「$w」，可在下方自定义添加');
    }
  }

  Widget _buildCustomWordCard(AppRepository repo) {
    return _HackerPanel(
      title: '06 // 向当前词书注入自定义新词',
      accent: _cyan,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _HackerInput(controller: _newWordCtrl, label: '英文单词 *')),
              const SizedBox(width: 8),
              Expanded(child: _HackerInput(controller: _newPhoneticCtrl, label: '音标 (可选)')),
            ],
          ),
          const SizedBox(height: 8),
          _HackerInput(controller: _newMeaningCtrl, label: '中文释义 *'),
          const SizedBox(height: 8),
          _HackerInput(controller: _newExampleCtrl, label: '英文例句 (可选)'),
          const SizedBox(height: 8),
          _HackerInput(controller: _newExampleCnCtrl, label: '例句中文翻译 (可选)'),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: _HackerActionButton(
              label: '注入到「${repo.currentBook.name}」',
              color: _cyan,
              onTap: () async {
                final word = _newWordCtrl.text.trim();
                final meaning = _newMeaningCtrl.text.trim();
                if (word.isEmpty || meaning.isEmpty) {
                  _appendLog('错误：英文单词和中文释义为必填项');
                  return;
                }
                await repo.hackInsertCustomWord(
                  word: word,
                  phonetic: _newPhoneticCtrl.text,
                  meaning: meaning,
                  example: _newExampleCtrl.text,
                  exampleCn: _newExampleCnCtrl.text,
                );
                _newWordCtrl.clear();
                _newPhoneticCtrl.clear();
                _newMeaningCtrl.clear();
                _newExampleCtrl.clear();
                _newExampleCnCtrl.clear();
                await _refreshStats();
                _appendLog('已成功注入自定义单词「$word」到「${repo.currentBook.name}」');
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFavoritesAndDangerCard(AppRepository repo) {
    return _HackerPanel(
      title: '07 // 收藏夹管理与高危重置区',
      accent: _danger,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _HackerActionButton(
            label: '随机收藏 20 词',
            color: _cyan,
            onTap: () async {
              final n = await repo.hackSeedRandomFavorites(20);
              await _refreshStats();
              _appendLog('已随机添加 $n 个单词到收藏夹');
            },
          ),
          _HackerActionButton(
            label: '清空收藏夹',
            color: _amber,
            onTap: () async {
              await repo.hackClearFavorites();
              await _refreshStats();
              _appendLog('收藏夹已全部清空');
            },
          ),
          _HackerActionButton(
            label: '仅清空打卡记录',
            color: _amber,
            onTap: () async {
              await repo.hackClearAllCheckinRecords();
              await _refreshStats();
              _appendLog('所有历史打卡记录已清空（已学单词保留）');
            },
          ),
          _HackerActionButton(
            label: '彻底重置全部个人数据',
            color: _danger,
            onTap: () => _confirmNuclearReset(repo),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmNuclearReset(AppRepository repo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0A140E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _danger, width: 1.2),
        ),
        title: const Text(
          '高危确认 // 清空全部个人数据',
          style: TextStyle(
            color: _danger,
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          '此操作将彻底清空所有背词进度、历史打卡记录与收藏夹（三套内置词库会被保留）。确定执行吗？',
          style: TextStyle(fontSize: 13.5, color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              '确认彻底清空',
              style: TextStyle(color: _danger, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await repo.hackResetAllUserData();
      await _refreshStats();
      _appendLog('已执行彻底重置：学习进度、打卡记录与收藏夹已全部清零');
    }
  }

  Widget _buildTerminalLogBox() {
    return Container(
      height: 112,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xF0020704),
        border: Border(
          top: BorderSide(color: _neon.withOpacity(0.45), width: 1),
        ),
      ),
      child: ListView.builder(
        itemCount: _logs.length,
        itemBuilder: (_, idx) => Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Text(
            _logs[idx],
            style: TextStyle(
              fontSize: 11.5,
              color: idx == 0 ? _neon : _neon.withOpacity(0.62),
            ),
          ),
        ),
      ),
    );
  }
}

class _HackerPanel extends StatelessWidget {
  const _HackerPanel({
    required this.title,
    required this.accent,
    required this.child,
  });

  final String title;
  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _HackerConsolePageState._panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withOpacity(0.45), width: 1),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.08),
            blurRadius: 16,
            spreadRadius: -2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: accent,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _TelemetryChip extends StatelessWidget {
  const _TelemetryChip(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: color.withOpacity(0.10),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(fontSize: 11.5),
          children: [
            TextSpan(
              text: '$label：',
              style: TextStyle(color: color.withOpacity(0.78)),
            ),
            TextSpan(
              text: value,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _HackerInput extends StatelessWidget {
  const _HackerInput({
    required this.controller,
    required this.label,
    this.isNumber = false,
  });

  final TextEditingController controller;
  final String label;
  final bool isNumber;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      style: const TextStyle(
        color: _HackerConsolePageState._neon,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 11.5, color: Colors.white60),
        isDense: true,
        filled: true,
        fillColor: Colors.black.withOpacity(0.55),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: _HackerConsolePageState._neon.withOpacity(0.35),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _HackerConsolePageState._neon),
        ),
      ),
    );
  }
}

class _HackerActionButton extends StatelessWidget {
  const _HackerActionButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: color.withOpacity(0.14),
          border: Border.all(color: color.withOpacity(0.75), width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _MatrixRainPainter extends CustomPainter {
  _MatrixRainPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const cols = 16;
    final colW = size.width / cols;
    final paint = Paint()..strokeWidth = 1.4;

    for (int i = 0; i < cols; i++) {
      final speed = 1.0 + (i % 4) * 0.4;
      final offset = ((progress * speed + (i * 0.17)) % 1.25) - 0.2;
      final x = i * colW + colW * 0.5;
      final yStart = offset * size.height;
      final len = 60.0 + (i % 3) * 30.0;

      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF00FF66).withOpacity(0.0),
          const Color(0xFF00FF66).withOpacity(0.14),
          const Color(0xFF00FF66).withOpacity(0.02),
        ],
      ).createShader(Rect.fromLTWH(x - 1, yStart, 2, len));

      canvas.drawLine(Offset(x, yStart), Offset(x, yStart + len), paint);

      final headAlpha = 0.20 + 0.10 * math.sin(progress * 2 * math.pi + i);
      canvas.drawCircle(
        Offset(x, yStart + len),
        1.5,
        Paint()..color = const Color(0xFF00FF66).withOpacity(headAlpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MatrixRainPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
