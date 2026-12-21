import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_repository.dart';
import '../models.dart';

/// Cyber Obsidian high-craft dark console with custom Chinese marked calendar
/// and strictly consistent data-sync controls.
class HackerConsolePage extends StatefulWidget {
  const HackerConsolePage({super.key});

  @override
  State<HackerConsolePage> createState() => _HackerConsolePageState();
}

class _HackerConsolePageState extends State<HackerConsolePage> {
  // Refined Cyber Obsidian palette (clean, high-contrast, modern glass aesthetic)
  static const Color _bgTop = Color(0xFF070C16);
  static const Color _bgBot = Color(0xFF0C1424);
  static const Color _cardBg = Color(0xD8111C2E);
  static const Color _emerald = Color(0xFF10E896);
  static const Color _cyan = Color(0xFF38BDF8);
  static const Color _amber = Color(0xFFFBBF24);
  static const Color _rose = Color(0xFFFB7185);
  static const Color _textMain = Color(0xFFF1F5F9);
  static const Color _textSub = Color(0xFF94A3B8);

  late final TextEditingController _streakCtrl;
  late final TextEditingController _totalDaysCtrl;
  late final TextEditingController _learnedCtrl;
  late final TextEditingController _dateStudiedCtrl;
  late final TextEditingController _dateReviewedCtrl;
  late final TextEditingController _dateNoteCtrl;

  late DateTime _calendarMonth;
  DateTime _selectedDate = DateTime.now();
  bool _selectedDateCheckedIn = true;
  final List<String> _logs = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _calendarMonth = DateTime(now.year, now.month, 1);

    final repo = context.read<AppRepository>();
    _streakCtrl = TextEditingController(text: '${repo.streakDays}');
    _totalDaysCtrl = TextEditingController(text: '${repo.totalCheckinDays}');
    _learnedCtrl = TextEditingController(text: '${repo.bookLearnedWords}');
    _dateStudiedCtrl = TextEditingController();
    _dateReviewedCtrl = TextEditingController();
    _dateNoteCtrl = TextEditingController();

    _loadDateFields(repo, _selectedDate);
    _appendLog('已接入「词迹」本地数据库 · 强一致联动引擎就绪');
  }

  @override
  void dispose() {
    _streakCtrl.dispose();
    _totalDaysCtrl.dispose();
    _learnedCtrl.dispose();
    _dateStudiedCtrl.dispose();
    _dateReviewedCtrl.dispose();
    _dateNoteCtrl.dispose();
    super.dispose();
  }

  void _loadDateFields(AppRepository repo, DateTime date) {
    final key = formatDateKey(date);
    final rec = repo.recordsByDate[key];
    _selectedDate = date;
    _selectedDateCheckedIn = rec?.checkedIn ?? true;
    _dateStudiedCtrl.text =
        '${(rec?.studiedCount ?? 0) > 0 ? rec!.studiedCount : repo.dailyGoal}';
    _dateReviewedCtrl.text = '${rec?.reviewedCount ?? 10}';
    _dateNoteCtrl.text = rec?.note ?? '';
  }

  void _syncSummaryInputs(AppRepository repo) {
    _streakCtrl.text = '${repo.streakDays}';
    _totalDaysCtrl.text = '${repo.totalCheckinDays}';
    _learnedCtrl.text = '${repo.bookLearnedWords}';
    _loadDateFields(repo, _selectedDate);
  }

  void _appendLog(String msg) {
    final now = DateTime.now();
    final ts =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    setState(() {
      _logs.insert(0, '[$ts] $msg');
      if (_logs.length > 25) _logs.removeLast();
    });
  }

  void _shiftMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _calendarMonth = DateTime(
        _calendarMonth.year,
        _calendarMonth.month + delta,
        1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();

    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _bgTop,
        colorScheme: const ColorScheme.dark(
          primary: _emerald,
          secondary: _cyan,
          surface: _cardBg,
        ),
      ),
      child: Scaffold(
        backgroundColor: _bgTop,
        body: Stack(
          children: [
            const Positioned.fill(
              child: RepaintBoundary(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_bgTop, _bgBot],
                      ),
                    ),
                    child: CustomPaint(painter: _ObsidianMeshPainter()),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  _buildTopBar(context, repo),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                      children: [
                        _buildHeroMetrics(repo),
                        const SizedBox(height: 14),
                        _buildMarkedCalendarCard(repo),
                        const SizedBox(height: 14),
                        _buildStreakAndLearnedCard(repo),
                        const SizedBox(height: 14),
                        _buildMaintenanceCard(repo),
                      ],
                    ),
                  ),
                  _buildCompactLogBar(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, AppRepository repo) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.pop(context);
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.white.withOpacity(0.06),
                border: Border.all(color: Colors.white.withOpacity(0.12)),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: _textMain,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '词迹控制台',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _textMain,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  '数据强一致联动 · 修改立即生效',
                  style: TextStyle(fontSize: 11.5, color: _textSub),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: _emerald.withOpacity(0.12),
              border: Border.all(color: _emerald.withOpacity(0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: _emerald,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  repo.currentBook.name,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _emerald,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroMetrics(AppRepository repo) {
    final pct = (repo.bookProgress * 100).toStringAsFixed(1);
    return Row(
      children: [
        Expanded(
          child: _MetricTile(
            label: '连续打卡',
            value: '${repo.streakDays}',
            unit: '天',
            accent: _emerald,
            icon: Icons.local_fire_department_rounded,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MetricTile(
            label: '已背单词',
            value: '${repo.bookLearnedWords}',
            unit: '$pct%',
            accent: _cyan,
            icon: Icons.auto_stories_rounded,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MetricTile(
            label: '累计打卡',
            value: '${repo.totalCheckinDays}',
            unit: '天',
            accent: _amber,
            icon: Icons.verified_rounded,
          ),
        ),
      ],
    );
  }

  /// Custom full-Chinese dark calendar with glowing checked-in badges on every marked day.
  Widget _buildMarkedCalendarCard(AppRepository repo) {
    final selectedKey = formatDateKey(_selectedDate);
    final todayKey = formatDateKey(DateTime.now());
    final firstWeekday = _calendarMonth.weekday; // 1=Mon..7=Sun
    final daysInMonth =
        DateTime(_calendarMonth.year, _calendarMonth.month + 1, 0).day;
    final leadingBlanks = firstWeekday - 1;
    final totalCells = leadingBlanks + daysInMonth;

    return _ObsidianCard(
      title: '日历打卡标记',
      subtitle: '绿标为已打卡，点任意日期修改并自动联动词数与连胜',
      accent: _emerald,
      trailing: GestureDetector(
        onTap: () {
          final now = DateTime.now();
          setState(() {
            _calendarMonth = DateTime(now.year, now.month, 1);
            _loadDateFields(repo, now);
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: _cyan.withOpacity(0.12),
          ),
          child: const Text(
            '回今天',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _cyan,
            ),
          ),
        ),
      ),
      child: Column(
        children: [
          // Month switcher
          Row(
            children: [
              _CircleIconBtn(
                icon: Icons.chevron_left_rounded,
                onTap: () => _shiftMonth(-1),
              ),
              Expanded(
                child: Text(
                  '${_calendarMonth.year} 年 ${_calendarMonth.month} 月',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: _textMain,
                  ),
                ),
              ),
              _CircleIconBtn(
                icon: Icons.chevron_right_rounded,
                onTap: () => _shiftMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Weekday header
          Row(
            children: const ['一', '二', '三', '四', '五', '六', '日']
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          // Calendar grid with explicit checked-in badges
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemBuilder: (context, idx) {
              if (idx < leadingBlanks) return const SizedBox.shrink();
              final day = idx - leadingBlanks + 1;
              final date = DateTime(_calendarMonth.year, _calendarMonth.month, day);
              final key = formatDateKey(date);
              final checkedIn = repo.recordsByDate[key]?.checkedIn ?? false;
              final isSelected = key == selectedKey;
              final isToday = key == todayKey;

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _loadDateFields(repo, date));
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    gradient: checkedIn
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              _emerald.withOpacity(0.32),
                              _emerald.withOpacity(0.14),
                            ],
                          )
                        : null,
                    color: checkedIn ? null : Colors.white.withOpacity(0.035),
                    border: Border.all(
                      width: isSelected ? 1.8 : (isToday ? 1.2 : 0.8),
                      color: isSelected
                          ? _amber
                          : (isToday
                              ? _cyan
                              : (checkedIn
                                  ? _emerald.withOpacity(0.55)
                                  : Colors.white.withOpacity(0.07))),
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        '$day',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: (checkedIn || isSelected || isToday)
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: checkedIn ? _emerald : _textMain,
                        ),
                      ),
                      if (checkedIn)
                        Positioned(
                          top: 3,
                          right: 3,
                          child: Icon(
                            Icons.check_circle_rounded,
                            size: 10,
                            color: _emerald.withOpacity(0.95),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          // Legend
          Row(
            children: [
              Icon(Icons.check_circle_rounded, size: 12, color: _emerald),
              const SizedBox(width: 4),
              const Text('已打卡', style: TextStyle(fontSize: 11, color: _textSub)),
              const SizedBox(width: 12),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: _cyan, width: 1.2),
                ),
              ),
              const SizedBox(width: 4),
              const Text('今天', style: TextStyle(fontSize: 11, color: _textSub)),
              const SizedBox(width: 12),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: _amber, width: 1.4),
                ),
              ),
              const SizedBox(width: 4),
              const Text('已选中', style: TextStyle(fontSize: 11, color: _textSub)),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: Colors.white.withOpacity(0.08), height: 1),
          const SizedBox(height: 12),

          // Selected date editor
          Row(
            children: [
              Text(
                selectedKey == todayKey ? '$selectedKey（今天）' : selectedKey,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _amber,
                ),
              ),
              const Spacer(),
              Text(
                _selectedDateCheckedIn ? '设为已打卡' : '设为未打卡',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _selectedDateCheckedIn ? _emerald : _textSub,
                ),
              ),
              const SizedBox(width: 4),
              Switch(
                value: _selectedDateCheckedIn,
                activeColor: _emerald,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedDateCheckedIn = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ObsidianInput(
                  controller: _dateStudiedCtrl,
                  label: '该日新学词数',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ObsidianInput(
                  controller: _dateReviewedCtrl,
                  label: '该日复习词数',
                  isNumber: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ObsidianInput(controller: _dateNoteCtrl, label: '该日学习心得（可选）'),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: _ObsidianButton(
              label: '应用该日打卡并联动同步',
              color: _emerald,
              filled: true,
              onTap: () async {
                final studied =
                    int.tryParse(_dateStudiedCtrl.text) ?? repo.dailyGoal;
                final reviewed = int.tryParse(_dateReviewedCtrl.text) ?? 0;
                final res = await repo.hackSetConsistentDateCheckin(
                  dateKey: selectedKey,
                  checkedIn: _selectedDateCheckedIn,
                  studiedCount: studied,
                  reviewedCount: reviewed,
                  note: _dateNoteCtrl.text,
                );
                if (!mounted) return;
                setState(() => _syncSummaryInputs(repo));
                final sign = res.wordsDelta >= 0
                    ? '+${res.wordsDelta}'
                    : '${res.wordsDelta}';
                _appendLog(
                  '$selectedKey → ${_selectedDateCheckedIn ? "已打卡" : "未打卡"}（已背 $sign 词，连胜 ${res.streakDays} 天）',
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreakAndLearnedCard(AppRepository repo) {
    return _ObsidianCard(
      title: '连续打卡 & 已背单词联动调节',
      subtitle: '自动保持打卡天数与词书进度一致，绝不矛盾',
      accent: _cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [7, 30, 100, 365].map((days) {
              return _ObsidianButton(
                label: '连胜 $days 天',
                color: _amber,
                onTap: () => _applyStreak(repo, days),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ObsidianInput(
                  controller: _streakCtrl,
                  label: '目标连续打卡天数',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 10),
              _ObsidianButton(
                label: '同步连胜',
                color: _emerald,
                onTap: () =>
                    _applyStreak(repo, int.tryParse(_streakCtrl.text) ?? 0),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: Colors.white.withOpacity(0.08), height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ObsidianInput(
                  controller: _totalDaysCtrl,
                  label: '目标累计已打卡天数',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 10),
              _ObsidianButton(
                label: '同步累计',
                color: _amber,
                onTap: () => _applyTotalDays(
                  repo,
                  int.tryParse(_totalDaysCtrl.text) ?? repo.totalCheckinDays,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ObsidianButton(
                label: '累计 +10 天',
                color: _amber,
                onTap: () => _applyTotalDays(repo, repo.totalCheckinDays + 10),
              ),
              _ObsidianButton(
                label: '累计 +30 天',
                color: _amber,
                onTap: () => _applyTotalDays(repo, repo.totalCheckinDays + 30),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: Colors.white.withOpacity(0.08), height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ObsidianInput(
                  controller: _learnedCtrl,
                  label: '目标已背词数 (0~${repo.bookTotalWords})',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 10),
              _ObsidianButton(
                label: '同步词数',
                color: _cyan,
                onTap: () => _applyLearned(
                  repo,
                  int.tryParse(_learnedCtrl.text) ?? repo.bookLearnedWords,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ObsidianButton(
                label: '+50 词',
                color: _cyan,
                onTap: () => _applyLearned(repo, repo.bookLearnedWords + 50),
              ),
              _ObsidianButton(
                label: '+200 词',
                color: _cyan,
                onTap: () => _applyLearned(repo, repo.bookLearnedWords + 200),
              ),
              _ObsidianButton(
                label: '100% 通关',
                color: _emerald,
                onTap: () => _applyLearned(repo, repo.bookTotalWords),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _applyStreak(AppRepository repo, int days) async {
    final res = await repo.hackSetConsistentStreak(days);
    if (!mounted) return;
    setState(() => _syncSummaryInputs(repo));
    _appendLog('连续打卡已设为 ${res.streakDays} 天（同步补齐 +${res.wordsSynced} 词）');
  }

  Future<void> _applyTotalDays(AppRepository repo, int totalDays) async {
    final res = await repo.hackSetConsistentTotalCheckins(totalDays);
    if (!mounted) return;
    setState(() => _syncSummaryInputs(repo));
    final sign = res.wordsDelta >= 0 ? '+${res.wordsDelta}' : '${res.wordsDelta}';
    _appendLog(
      '累计已打卡已同步为 ${res.totalDays} 天（连胜 ${res.streakDays} 天，已背 $sign 词）',
    );
  }

  Future<void> _applyLearned(AppRepository repo, int count) async {
    final res = await repo.hackSetConsistentLearnedCount(count);
    if (!mounted) return;
    setState(() => _syncSummaryInputs(repo));
    final sign = res.delta >= 0 ? '+${res.delta}' : '${res.delta}';
    _appendLog('已背词数已同步为 ${res.learnedNow} 词（变化 $sign 词）');
  }

  Widget _buildMaintenanceCard(AppRepository repo) {
    return _ObsidianCard(
      title: '词书切换与复习维护',
      subtitle: '含全新四级 / 六级 / 考研 / 高中精炼核心词库',
      accent: _amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: repo.allBooks.map((book) {
              final active = book.id == repo.currentBookId;
              return _ObsidianButton(
                label: active ? '✓ ${book.name}' : book.name,
                color: active ? _emerald : _cyan,
                filled: active,
                onTap: () async {
                  await repo.setCurrentBook(book.id);
                  if (!mounted) return;
                  setState(() => _syncSummaryInputs(repo));
                  _appendLog('切换词书 → ${book.name}');
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ObsidianButton(
                label: '生成 30 待复习',
                color: _amber,
                onTap: () async {
                  final n = await repo.hackForceDueReviews(limit: 30);
                  _appendLog('已生成 $n 个今日待复习单词');
                },
              ),
              _ObsidianButton(
                label: '清空今日待复习',
                color: _emerald,
                onTap: () async {
                  final n = await repo.hackClearDueReviews();
                  _appendLog('已顺延 $n 个待复习单词');
                },
              ),
              _ObsidianButton(
                label: '重置全部进度',
                color: _rose,
                onTap: () => _confirmReset(repo),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReset(AppRepository repo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F1829),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: _rose.withOpacity(0.5), width: 1),
        ),
        title: const Text(
          '确认重置全部进度？',
          style: TextStyle(color: _rose, fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          '将清空所有已背词进度、历史打卡记录与收藏夹（四套精炼词库保留）。',
          style: TextStyle(fontSize: 13.5, color: _textSub),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消', style: TextStyle(color: _textSub)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              '确认重置',
              style: TextStyle(color: _rose, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await repo.hackResetAllUserData();
      if (!mounted) return;
      setState(() => _syncSummaryInputs(repo));
      _appendLog('已重置全部学习进度与打卡记录');
    }
  }

  Widget _buildCompactLogBar() {
    return Container(
      height: 68,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xF0050911),
        border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
      ),
      child: ListView.builder(
        itemCount: _logs.length,
        itemBuilder: (_, idx) => Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            _logs[idx],
            style: TextStyle(
              fontSize: 11,
              color: idx == 0 ? _emerald : _textSub.withOpacity(0.72),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.accent,
    required this.icon,
  });

  final String label;
  final String value;
  final String unit;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: _HackerConsolePageState._cardBg,
        border: Border.all(color: Colors.white.withOpacity(0.09)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: _HackerConsolePageState._textSub,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: _HackerConsolePageState._textMain,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                unit,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ObsidianCard extends StatelessWidget {
  const _ObsidianCard({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.child,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: _HackerConsolePageState._cardBg,
        border: Border.all(color: Colors.white.withOpacity(0.09)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3.5,
                height: 16,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _HackerConsolePageState._textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: _HackerConsolePageState._textSub,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: Colors.white.withOpacity(0.06),
          border: Border.all(color: Colors.white.withOpacity(0.10)),
        ),
        child: Icon(icon, size: 19, color: _HackerConsolePageState._textMain),
      ),
    );
  }
}

class _ObsidianInput extends StatelessWidget {
  const _ObsidianInput({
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
        color: _HackerConsolePageState._textMain,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          fontSize: 12,
          color: _HackerConsolePageState._textSub,
        ),
        isDense: true,
        filled: true,
        fillColor: Colors.black.withOpacity(0.28),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: _HackerConsolePageState._emerald,
            width: 1.2,
          ),
        ),
      ),
    );
  }
}

class _ObsidianButton extends StatelessWidget {
  const _ObsidianButton({
    required this.label,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: filled ? color : color.withOpacity(0.12),
          border: Border.all(
            color: filled ? color : color.withOpacity(0.45),
            width: 1,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: filled ? const Color(0xFF04140D) : color,
          ),
        ),
      ),
    );
  }
}

class _ObsidianMeshPainter extends CustomPainter {
  const _ObsidianMeshPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final topGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF10E896).withOpacity(0.12),
          const Color(0xFF10E896).withOpacity(0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.15, size.height * 0.08),
          radius: size.width * 0.65,
        ),
      );
    canvas.drawCircle(
      Offset(size.width * 0.15, size.height * 0.08),
      size.width * 0.65,
      topGlow,
    );

    final rightGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF38BDF8).withOpacity(0.10),
          const Color(0xFF38BDF8).withOpacity(0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.88, size.height * 0.42),
          radius: size.width * 0.55,
        ),
      );
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.42),
      size.width * 0.55,
      rightGlow,
    );
  }

  @override
  bool shouldRepaint(covariant _ObsidianMeshPainter oldDelegate) => false;
}
