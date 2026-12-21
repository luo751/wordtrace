import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../models.dart';
import 'liquid_glass.dart';

/// Three large thumb-friendly recall buttons with semantic tints & spring haptic feedback.
class RecallButtons extends StatelessWidget {
  const RecallButtons({
    super.key,
    required this.onSelect,
  });

  final ValueChanged<RecallRating> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _RecallButtonItem(
            label: '不认识',
            subLabel: '明天重学',
            color: AppColors.forget,
            icon: Icons.close_rounded,
            onTap: () => onSelect(RecallRating.forget),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _RecallButtonItem(
            label: '模糊',
            subLabel: '明天巩固',
            color: AppColors.vague,
            icon: Icons.help_outline_rounded,
            onTap: () => onSelect(RecallRating.vague),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _RecallButtonItem(
            label: '认识',
            subLabel: '拉长间隔',
            color: AppColors.know,
            icon: Icons.check_rounded,
            onTap: () => onSelect(RecallRating.know),
          ),
        ),
      ],
    );
  }
}

class _RecallButtonItem extends StatefulWidget {
  const _RecallButtonItem({
    required this.label,
    required this.subLabel,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String subLabel;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_RecallButtonItem> createState() => _RecallButtonItemState();
}

class _RecallButtonItemState extends State<_RecallButtonItem> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutBack,
        child: LiquidGlassSurface(
          borderRadius: 22,
          blur: 18,
          tintColor: widget.color,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withOpacity(isDark ? 0.28 : 0.16),
                ),
                child: Icon(widget.icon, size: 18, color: widget.color),
              ),
              const SizedBox(height: 6),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppColors.lightText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.subLabel,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? AppColors.darkSubText : AppColors.lightSubText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
