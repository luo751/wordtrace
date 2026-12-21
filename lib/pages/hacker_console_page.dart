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

class _HackerConsolePageState extends State<HackerConsolePage> {
  static const Color _bg = Color(0xFF040A06);
  static const Color _panel = Color(0xE007150C);
  static const Color _neon = Color(0xFF00FF66);
  static const Color _cyan = Color(0xFF00F0FF);
  static const Color _amber = Color(0xFFFFB000);
  static const Color _danger = Color(0xFFFF3355);

  late final TextEditingController _streakCtrl;
  late final TextEditingController _learnedCtrl;
  late final TextEditingController _dateStudiedCtrl;
  late final TextEditingController _dateReviewedCtrl;
  late final TextEditingController _dateNoteCtrl;

  DateTime _selectedDate = DateTime.now();
  bool _selectedDateCheckedIn = true;
  final List<String> _logs = [];

  @override
  void initState() {
    super.initState();
    final repo = context.read<AppRepository>();
    _streakCtrl = TextEditingController(text: '${repo.streakDays}');
    _learnedCtrl = TextEditingController(text: '${repo.bookLearnedWords}');
    _dateStudiedCtrl = TextEditingController();
    _dateReviewedCtrl = TextEditingController();
    _dateNoteCtrl = TextEditingController();

    _loadDateFields(repo, _selectedDate);
    _appendLog('系统启动 // 已连接「词迹」本地数据库（强一致联动模式）');
  }

  @override
  void dispose() {
    _streakCtrl.dispose();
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
    _learnedCtrl.text = '${repo.bookLearnedWords}';
    _loadDateFields(repo, _selectedDate);
  }

  void _appendLog(String msg) {
    final now = DateTime.now();
    final ts =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    setState(() {
      _logs.insert(0, '[$ts] > $msg');
      if (_logs.length > 30) _logs.removeLast();
    });
  }

  Future<void> _pickDate(AppRepository repo) async {
    HapticFeedback.selectionClick();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      helpText: '选择要修改打卡状态的日期',
      cancelText: '取消',
      confirmText: '确定',
      builder: (ctx, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _neon,
              onPrimary: Color(0xFF04140A),
              surface: Color(0xFF081A0F),
              onSurface: Colors.white,
            ),
            dialogBackgroundColor: const Color(0xFF06130B),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _loadDateFields(repo, picked));
      _appendLog('已选中日期：${formatDateKey(picked)}');
    }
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
            // Static RepaintBoundary cyber grid (zero per-frame GPU overhead)
            const Positioned.fill(
              child: RepaintBoundary(
                child: IgnorePointer(
                  child: CustomPaint(painter: _CyberGridPainter()),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  _buildHeader(context, repo),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                      children: [
                        _buildTelemetryCard(repo),
                        const SizedBox(height: 12),
                        _buildStreakAndLearnedCard(repo),
                        const SizedBox(height: 12),
                        _buildDatePickerCheckinCard(repo),
                        const SizedBox(height: 12),
                        _buildQuickMaintenanceCard(repo),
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
        color: _bg.withOpacity(0.92),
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
                  '自动联动同步 · 保证全部数据严丝合缝',
                  style: TextStyle(color: _cyan, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              color: _neon.withOpacity(0.14),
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
      title: '00 // 实时数据总览',
      accent: _cyan,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _TelemetryChip('连续打卡', '${repo.streakDays} 天', _neon),
          _TelemetryChip('累计打卡', '${repo.totalCheckinDays} 天', _cyan),
          _TelemetryChip(
            '已背单词',
            '${repo.bookLearnedWords}/${repo.bookTotalWords} ($pct%)',
            _neon,
          ),
          _TelemetryChip('今日新学', '${repo.todayStudied} 词', _cyan),
          _TelemetryChip('待复习', '${repo.dueReviewCount} 词', _amber),
        ],
      ),
    );
  }

  Widget _buildStreakAndLearnedCard(AppRepository repo) {
    return _HackerPanel(
      title: '01 // 连续打卡 & 已背词数（自动联动）',
      accent: _neon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '调整连续打卡天数（会自动同步补齐对应已背词数）：',
            style: TextStyle(fontSize: 12, color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [7, 30, 100, 365].map((days) {
              return _HackerActionButton(
                label: '连续 $days 天',
                color: _amber,
                onTap: () => _applyStreak(repo, days),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _HackerInput(
                  controller: _streakCtrl,
                  label: '目标连续打卡天数',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 10),
              _HackerActionButton(
                label: '同步连胜',
                color: _neon,
                onTap: () =>
                    _applyStreak(repo, int.tryParse(_streakCtrl.text) ?? 0),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: _neon.withOpacity(0.22), height: 1),
          const SizedBox(height: 12),
          const Text(
            '调整当前词书已背单词总数（会自动联动今日新学与打卡状态）：',
            style: TextStyle(fontSize: 12, color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _HackerInput(
                  controller: _learnedCtrl,
                  label: '目标已背词数 (0~${repo.bookTotalWords})',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 10),
              _HackerActionButton(
                label: '同步已背数',
                color: _cyan,
                onTap: () => _applyLearnedCount(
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
              _HackerActionButton(
                label: '+50 词',
                color: _cyan,
                onTap: () =>
                    _applyLearnedCount(repo, repo.bookLearnedWords + 50),
              ),
              _HackerActionButton(
                label: '+200 词',
                color: _cyan,
                onTap: () =>
                    _applyLearnedCount(repo, repo.bookLearnedWords + 200),
              ),
              _HackerActionButton(
                label: '100% 通关',
                color: _neon,
                onTap: () => _applyLearnedCount(repo, repo.bookTotalWords),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _applyStreak(AppRepository repo, int targetDays) async {
    final res = await repo.hackSetConsistentStreak(targetDays);
    if (!mounted) return;
    setState(() => _syncSummaryInputs(repo));
    _appendLog(
      '连续打卡已同步为 ${res.streakDays} 天（自动补齐已背单词 +${res.wordsSynced} 词）',
    );
  }

  Future<void> _applyLearnedCount(AppRepository repo, int targetCount) async {
    final res = await repo.hackSetConsistentLearnedCount(targetCount);
    if (!mounted) return;
    setState(() => _syncSummaryInputs(repo));
    final sign = res.delta >= 0 ? '+${res.delta}' : '${res.delta}';
    _appendLog(
      '已背单词已同步为 ${res.learnedNow} 词（变化 $sign 词，今日记录与打卡已联动校准）',
    );
  }

  Widget _buildDatePickerCheckinCard(AppRepository repo) {
    final dateKey = formatDateKey(_selectedDate);
    final isToday = dateKey == formatDateKey(DateTime.now());

    return _HackerPanel(
      title: '02 // 指定日期打卡（点选日历，自动联动词数与连胜）',
      accent: _amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Visual calendar picker trigger
          GestureDetector(
            onTap: () => _pickDate(repo),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.black.withOpacity(0.55),
                border: Border.all(color: _amber.withOpacity(0.75), width: 1.1),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_rounded,
                      color: _amber, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isToday ? '$dateKey（今天）' : dateKey,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _amber,
                      ),
                    ),
                  ),
                  const Text(
                    '点击选日期 ▾',
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _HackerInput(
                  controller: _dateStudiedCtrl,
                  label: '该日新学词数',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HackerInput(
                  controller: _dateReviewedCtrl,
                  label: '该日复习词数',
                  isNumber: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _HackerInput(controller: _dateNoteCtrl, label: '该日学习心得（可选）'),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text(
                '完成该日打卡：',
                style: TextStyle(fontSize: 12.5, color: _amber),
              ),
              Switch(
                value: _selectedDateCheckedIn,
                activeColor: _amber,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedDateCheckedIn = v);
                },
              ),
              const Spacer(),
              _HackerActionButton(
                label: '应用并联动同步',
                color: _amber,
                onTap: () async {
                  final studied =
                      int.tryParse(_dateStudiedCtrl.text) ?? repo.dailyGoal;
                  final reviewed = int.tryParse(_dateReviewedCtrl.text) ?? 0;
                  final res = await repo.hackSetConsistentDateCheckin(
                    dateKey: dateKey,
                    checkedIn: _selectedDateCheckedIn,
                    studiedCount: studied,
                    reviewedCount: reviewed,
                    note: _dateNoteCtrl.text,
                  );
                  if (!mounted) return;
                  setState(() => _syncSummaryInputs(repo));
                  final deltaTxt = res.wordsDelta >= 0
                      ? '+${res.wordsDelta}'
                      : '${res.wordsDelta}';
                  _appendLog(
                    '$dateKey 已设为「${_selectedDateCheckedIn ? "已打卡" : "未打卡"}」'
                    ' → 已背单词 $deltaTxt 词，当前连续打卡 ${res.streakDays} 天',
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickMaintenanceCard(AppRepository repo) {
    return _HackerPanel(
      title: '03 // 词书切换、复习队列与重置',
      accent: _cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                  if (!mounted) return;
                  setState(() => _syncSummaryInputs(repo));
                  _appendLog('已切换当前词书 -> 「${book.name}」');
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HackerActionButton(
                label: '生成 30 待复习',
                color: _amber,
                onTap: () async {
                  final n = await repo.hackForceDueReviews(limit: 30);
                  _appendLog('已将 $n 个已学词设为今日待复习');
                },
              ),
              _HackerActionButton(
                label: '清空今日待复习',
                color: _neon,
                onTap: () async {
                  final n = await repo.hackClearDueReviews();
                  _appendLog('已将 $n 个今日待复习单词延后 30 天');
                },
              ),
              _HackerActionButton(
                label: '重置全部数据',
                color: _danger,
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
        backgroundColor: const Color(0xFF0A140E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _danger, width: 1.2),
        ),
        title: const Text(
          '高危确认 // 重置全部个人数据',
          style: TextStyle(
            color: _danger,
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          '将清空所有已背词进度、打卡记录和收藏夹（保留词库）。确认执行？',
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
              '确认重置',
              style: TextStyle(color: _danger, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await repo.hackResetAllUserData();
      if (!mounted) return;
      setState(() => _syncSummaryInputs(repo));
      _appendLog('已彻底重置所有学习进度与打卡记录');
    }
  }

  Widget _buildTerminalLogBox() {
    return Container(
      height: 98,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xF5020704),
        border: Border(
          top: BorderSide(color: _neon.withOpacity(0.42), width: 1),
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
        border: Border.all(color: accent.withOpacity(0.42), width: 1),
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

/// Static subtle cyber grid painted once onto a cached GPU layer.
class _CyberGridPainter extends CustomPainter {
  const _CyberGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFF00FF66).withOpacity(0.055)
      ..strokeWidth = 0.7;

    const step = 36.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF00FF66).withOpacity(0.09),
          const Color(0xFF00FF66).withOpacity(0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.5, size.height * 0.15),
          radius: size.width * 0.7,
        ),
      );
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.15),
      size.width * 0.7,
      glowPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CyberGridPainter oldDelegate) => false;
}
