import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_repository.dart';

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
  late final TextEditingController _studiedCtrl;
  late final TextEditingController _reviewedCtrl;
  late final TextEditingController _goalCtrl;
  late final TextEditingController _streakCtrl;

  bool _todayCheckedIn = false;
  Map<String, int> _tableCounts = {};
  final List<String> _logs = [];

  @override
  void initState() {
    super.initState();
    _rainCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    final repo = context.read<AppRepository>();
    _studiedCtrl = TextEditingController(text: '${repo.todayStudied}');
    _reviewedCtrl = TextEditingController(text: '${repo.todayReviewed}');
    _goalCtrl = TextEditingController(text: '${repo.dailyGoal}');
    _streakCtrl = TextEditingController(text: '30');
    _todayCheckedIn = repo.todayCheckedIn;

    _appendLog('BOOT // ROOT SHELL ATTACHED TO word_checkin_v2.db');
    _appendLog('AUTH // PRIVILEGE LEVEL: GOD_MODE [OK]');
    _refreshStats();
  }

  @override
  void dispose() {
    _rainCtrl.dispose();
    _studiedCtrl.dispose();
    _reviewedCtrl.dispose();
    _goalCtrl.dispose();
    _streakCtrl.dispose();
    super.dispose();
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

  Future<void> _refreshStats() async {
    final repo = context.read<AppRepository>();
    final counts = await repo.getDbTableCounts();
    if (!mounted) return;
    setState(() {
      _tableCounts = counts;
      _studiedCtrl.text = '${repo.todayStudied}';
      _reviewedCtrl.text = '${repo.todayReviewed}';
      _goalCtrl.text = '${repo.dailyGoal}';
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
            // Subtle animated Matrix rain background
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
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                      children: [
                        _buildDbStatusBar(repo),
                        const SizedBox(height: 12),
                        _buildTodayOverrideCard(repo),
                        const SizedBox(height: 12),
                        _buildStreakInjectorCard(repo),
                        const SizedBox(height: 12),
                        _buildBookAndReviewCard(repo),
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
        color: _bg.withOpacity(0.85),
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
                'EXIT',
                style: TextStyle(
                  fontFamily: 'monospace',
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
                  'ROOT@WORD_CHECKIN:~#',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: _neon,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                Text(
                  'LOCAL SQLITE GOD-MODE CONSOLE',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: _cyan,
                    fontSize: 10.5,
                  ),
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
              repo.currentBookId.toUpperCase(),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _neon,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDbStatusBar(AppRepository repo) {
    return _HackerPanel(
      title: '00 // LIVE_DB_TELEMETRY',
      accent: _cyan,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _TelemetryChip('WORDS', '${_tableCounts['words'] ?? 0}', _cyan),
          _TelemetryChip(
            'LEARNED',
            '${repo.bookLearnedWords}/${repo.bookTotalWords}',
            _neon,
          ),
          _TelemetryChip('DUE', '${repo.dueReviewCount}', _amber),
          _TelemetryChip('STREAK', '${repo.streakDays}d', _neon),
          _TelemetryChip('CHECKINS', '${repo.totalCheckinDays}d', _cyan),
          _TelemetryChip('FAVS', '${_tableCounts['favorites'] ?? 0}', _amber),
        ],
      ),
    );
  }

  Widget _buildTodayOverrideCard(AppRepository repo) {
    return _HackerPanel(
      title: '01 // TODAY_STATS_OVERRIDE',
      accent: _neon,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _HackerInput(controller: _studiedCtrl, label: '今日新学')),
              const SizedBox(width: 8),
              Expanded(child: _HackerInput(controller: _reviewedCtrl, label: '今日复习')),
              const SizedBox(width: 8),
              Expanded(child: _HackerInput(controller: _goalCtrl, label: '每日目标')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text(
                'TODAY_CHECKIN_FLAG:',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: _neon,
                ),
              ),
              const SizedBox(width: 8),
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
                label: 'APPLY OVERRIDE',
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
                  );
                  await _refreshStats();
                  _appendLog(
                    'EXEC TODAY_OVERRIDE studied=$s reviewed=$r goal=$g checkin=$_todayCheckedIn [200 OK]',
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStreakInjectorCard(AppRepository repo) {
    return _HackerPanel(
      title: '02 // STREAK_TIME_MACHINE',
      accent: _amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [7, 30, 100, 365].map((days) {
              return _HackerActionButton(
                label: 'INJECT ${days}D',
                color: _amber,
                onTap: () async {
                  await repo.hackInjectStreak(days);
                  await _refreshStats();
                  _appendLog('SQL INJECT daily_records streak=${days}d [DONE]');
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
                  label: '自定义连续打卡天数',
                ),
              ),
              const SizedBox(width: 10),
              _HackerActionButton(
                label: 'EXECUTE',
                color: _neon,
                onTap: () async {
                  final d = int.tryParse(_streakCtrl.text) ?? 7;
                  await repo.hackInjectStreak(d);
                  await _refreshStats();
                  _appendLog('SQL INJECT custom streak=${d}d [DONE]');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBookAndReviewCard(AppRepository repo) {
    return _HackerPanel(
      title: '03 // BOOK_&_MEMORY_CURVE_OPS (${repo.currentBook.name})',
      accent: _cyan,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _HackerActionButton(
            label: '+100 已学词',
            color: _cyan,
            onTap: () async {
              final n = await repo.hackBoostBookProgress(100);
              await _refreshStats();
              _appendLog('BOOST ${repo.currentBookId} +$n words learned');
            },
          ),
          _HackerActionButton(
            label: '+500 已学词',
            color: _cyan,
            onTap: () async {
              final n = await repo.hackBoostBookProgress(500);
              await _refreshStats();
              _appendLog('BOOST ${repo.currentBookId} +$n words learned');
            },
          ),
          _HackerActionButton(
            label: '100% 通关词书',
            color: _neon,
            onTap: () async {
              final n = await repo.hackBoostBookProgress(-1);
              await _refreshStats();
              _appendLog('COMPLETE_BOOK ${repo.currentBookId} (+$n words)');
            },
          ),
          _HackerActionButton(
            label: '生成 30 待复习',
            color: _amber,
            onTap: () async {
              final n = await repo.hackForceDueReviews(limit: 30);
              await _refreshStats();
              _appendLog('FORCE_DUE count=$n (next_review=TODAY)');
            },
          ),
          _HackerActionButton(
            label: '清空今日待复习',
            color: _neon,
            onTap: () async {
              final n = await repo.hackClearDueReviews();
              await _refreshStats();
              _appendLog('CLEAR_DUE shifted=$n words (+30d)');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFavoritesAndDangerCard(AppRepository repo) {
    return _HackerPanel(
      title: '04 // FAVORITES_&_NUCLEAR_ZONE',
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
              _appendLog('SEED_FAVORITES +$n random entries');
            },
          ),
          _HackerActionButton(
            label: '清空收藏夹',
            color: _amber,
            onTap: () async {
              await repo.hackClearFavorites();
              await _refreshStats();
              _appendLog('DELETE FROM favorites [OK]');
            },
          ),
          _HackerActionButton(
            label: 'WIPE ALL PROGRESS',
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
          'CONFIRM // WIPE ALL DATA',
          style: TextStyle(
            fontFamily: 'monospace',
            color: _danger,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          '将清空所有背词进度、打卡记录与收藏夹（三套词库会保留）。确认执行？',
          style: TextStyle(fontSize: 13.5, color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ABORT', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'EXECUTE WIPE',
              style: TextStyle(color: _danger, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await repo.hackResetAllUserData();
      await _refreshStats();
      _appendLog('NUCLEAR_WIPE // progress + records + favorites CLEARED');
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
              fontFamily: 'monospace',
              fontSize: 11,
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
              fontFamily: 'monospace',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: accent,
              letterSpacing: 0.5,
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
          style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
          children: [
            TextSpan(
              text: '$label: ',
              style: TextStyle(color: color.withOpacity(0.75)),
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
  const _HackerInput({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      style: const TextStyle(
        fontFamily: 'monospace',
        color: _HackerConsolePageState._neon,
        fontSize: 14,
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
            fontFamily: 'monospace',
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
    const cols = 18;
    final colW = size.width / cols;
    final paint = Paint()..strokeWidth = 1.4;

    for (int i = 0; i < cols; i++) {
      final speed = 1.0 + (i % 4) * 0.45;
      final offset = ((progress * speed + (i * 0.17)) % 1.25) - 0.2;
      final x = i * colW + colW * 0.5;
      final yStart = offset * size.height;
      final len = 65.0 + (i % 3) * 35.0;

      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF00FF66).withOpacity(0.0),
          const Color(0xFF00FF66).withOpacity(0.16),
          const Color(0xFF00FF66).withOpacity(0.02),
        ],
      ).createShader(Rect.fromLTWH(x - 1, yStart, 2, len));

      canvas.drawLine(Offset(x, yStart), Offset(x, yStart + len), paint);

      // Small glowing head dot
      final headAlpha = 0.22 + 0.12 * math.sin(progress * 2 * math.pi + i);
      canvas.drawCircle(
        Offset(x, yStart + len),
        1.6,
        Paint()..color = const Color(0xFF00FF66).withOpacity(headAlpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MatrixRainPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
