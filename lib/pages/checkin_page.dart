import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../data/app_repository.dart';
import '../models.dart';
import '../widgets/liquid_glass.dart';

class CheckinPage extends StatefulWidget {
  const CheckinPage({super.key, this.showBackButton = false});

  final bool showBackButton;

  @override
  State<CheckinPage> createState() => _CheckinPageState();
}

class _CheckinPageState extends State<CheckinPage> {
  late DateTime _displayMonth;
  late String _selectedDateKey;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayMonth = DateTime(now.year, now.month, 1);
    _selectedDateKey = formatDateKey(now);
  }

  void _shiftMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _displayMonth = DateTime(_displayMonth.year, _displayMonth.month + delta, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;
    final selectedRec = repo.recordsByDate[_selectedDateKey];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 112),
        children: [
          LiquidGlassHeader(
            title: '学习打卡',
            subtitle: '每一天的积累都清晰可见',
            leading: widget.showBackButton
                ? LiquidGlassPill(
                    onTap: () => Navigator.pop(context),
                    padding: const EdgeInsets.all(9),
                    child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17),
                  )
                : null,
          ),
          const SizedBox(height: 6),

          // Streak & Total Stats Card
          Row(
            children: [
              Expanded(
                child: LiquidGlassSurface(
                  borderRadius: 24,
                  blur: 20,
                  tintColor: AppColors.accentAmber,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.local_fire_department_rounded,
                              size: 18, color: AppColors.accentAmber),
                          SizedBox(width: 6),
                          Text('连续打卡', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${repo.streakDays} 天',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LiquidGlassSurface(
                  borderRadius: 24,
                  blur: 20,
                  tintColor: AppColors.primary,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_month_rounded,
                            size: 18,
                            color: isDark
                                ? AppColors.primaryLight
                                : AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          const Text('累计打卡', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${repo.totalCheckinDays} 天',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Heatmap-style Liquid Calendar
          LiquidGlassSurface(
            borderRadius: 28,
            blur: 22,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              children: [
                Row(
                  children: [
                    LiquidGlassPill(
                      onTap: () => _shiftMonth(-1),
                      padding: const EdgeInsets.all(7),
                      child: const Icon(Icons.chevron_left_rounded, size: 20),
                    ),
                    Expanded(
                      child: Text(
                        '${_displayMonth.year} 年 ${_displayMonth.month} 月',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    LiquidGlassPill(
                      onTap: () => _shiftMonth(1),
                      padding: const EdgeInsets.all(7),
                      child: const Icon(Icons.chevron_right_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: const ['一', '二', '三', '四', '五', '六', '日']
                      .map(
                        (d) => Expanded(
                          child: Center(
                            child: Text(
                              d,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 10),
                _buildCalendarGrid(repo, isDark),
                const SizedBox(height: 12),
                // Legend
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('热度：', style: TextStyle(fontSize: 11, color: subColor)),
                    for (final alpha in [0.16, 0.38, 0.65, 0.95])
                      Container(
                        margin: const EdgeInsets.only(left: 4),
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: AppColors.primary.withOpacity(alpha),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Selected Date Detail + Edit Action
          LiquidGlassSurface(
            borderRadius: 24,
            blur: 18,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _selectedDateKey == formatDateKey(DateTime.now())
                          ? '今天 ($_selectedDateKey)'
                          : _selectedDateKey,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    LiquidGlassPill(
                      onTap: () => _openEditSheet(context, repo, selectedRec),
                      tintColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        '编辑打卡',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.primaryLight
                              : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (selectedRec == null ||
                    (selectedRec.totalCount == 0 && !selectedRec.checkedIn))
                  Text(
                    '这一天没有学习记录，点击右上角可补记或添加打卡标记。',
                    style: TextStyle(fontSize: 13, color: subColor),
                  )
                else ...[
                  Text(
                    '新学 ${selectedRec.studiedCount} 词 · 复习 ${selectedRec.reviewedCount} 词 · ${selectedRec.checkedIn ? "已打卡" : "未打卡"}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: selectedRec.checkedIn ? AppColors.know : subColor,
                    ),
                  ),
                  if (selectedRec.note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '备注：${selectedRec.note}',
                      style: TextStyle(fontSize: 13, color: subColor),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarGrid(AppRepository repo, bool isDark) {
    final firstWeekday = _displayMonth.weekday; // 1=Mon .. 7=Sun
    final daysInMonth =
        DateTime(_displayMonth.year, _displayMonth.month + 1, 0).day;
    final leadingBlanks = firstWeekday - 1;
    final totalCells = leadingBlanks + daysInMonth;
    final todayKey = formatDateKey(DateTime.now());

    return GridView.builder(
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
        final date = DateTime(_displayMonth.year, _displayMonth.month, day);
        final key = formatDateKey(date);
        final rec = repo.recordsByDate[key];
        final isSelected = key == _selectedDateKey;
        final isToday = key == todayKey;
        final checkedIn = rec?.checkedIn ?? false;
        final total = rec?.totalCount ?? 0;

        Color? fillColor;
        if (checkedIn) {
          final intensity = (total >= 40)
              ? 0.92
              : (total >= 20)
                  ? 0.68
                  : 0.45;
          fillColor = AppColors.primary.withOpacity(intensity);
        } else if (total > 0) {
          fillColor = AppColors.primary.withOpacity(0.18);
        }

        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _selectedDateKey = key);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: fillColor ??
                  (isDark
                      ? Colors.white.withOpacity(0.04)
                      : Colors.white.withOpacity(0.45)),
              border: Border.all(
                width: isSelected ? 1.8 : (isToday ? 1.3 : 0.8),
                color: isSelected
                    ? AppColors.accentAmber
                    : (isToday
                        ? AppColors.primary
                        : Colors.white.withOpacity(isDark ? 0.08 : 0.65)),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: (checkedIn || isToday || isSelected)
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: checkedIn
                        ? Colors.white
                        : (isDark ? AppColors.darkText : AppColors.lightText),
                  ),
                ),
                if (checkedIn)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFFD580),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openEditSheet(
    BuildContext context,
    AppRepository repo,
    DailyRecord? existing,
  ) async {
    bool checkedIn = existing?.checkedIn ?? true;
    final studiedCtrl =
        TextEditingController(text: '${existing?.studiedCount ?? 0}');
    final reviewedCtrl =
        TextEditingController(text: '${existing?.reviewedCount ?? 0}');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            0,
            14,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: LiquidGlassSurface(
            borderRadius: 28,
            blur: 26,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '编辑学习打卡 · $_selectedDateKey',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('点亮当天打卡标记'),
                  value: checkedIn,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setSheetState(() => checkedIn = v),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: studiedCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '新学词数',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: reviewedCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '复习词数',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: '学习心得（可选）',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: LiquidGlassButton(
                    filled: true,
                    tintColor: AppColors.primary,
                    borderRadius: 18,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    onTap: () async {
                      await repo.saveDailyRecord(
                        dateKey: _selectedDateKey,
                        studiedCount: int.tryParse(studiedCtrl.text) ?? 0,
                        reviewedCount: int.tryParse(reviewedCtrl.text) ?? 0,
                        checkedIn: checkedIn,
                        note: noteCtrl.text,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Center(
                      child: Text(
                        '保存记录',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
