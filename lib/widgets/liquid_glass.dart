import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';

/// Soft animated aurora mesh background that makes Liquid Glass surfaces shine.
class LiquidAuroraBackground extends StatefulWidget {
  const LiquidAuroraBackground({
    super.key,
    required this.child,
    this.accentHero = false,
  });

  final Widget child;
  final bool accentHero;

  @override
  State<LiquidAuroraBackground> createState() => _LiquidAuroraBackgroundState();
}

class _LiquidAuroraBackgroundState extends State<LiquidAuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgTop = isDark ? const Color(0xFF0A1222) : const Color(0xFFEAF3FF);
    final bgMid = isDark ? const Color(0xFF0F1B33) : const Color(0xFFF3F8FF);
    final bgBot = isDark ? const Color(0xFF0B1426) : const Color(0xFFF8FBFF);

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [bgTop, bgMid, bgBot],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value * 2 * math.pi;
                return CustomPaint(
                  painter: _AuroraOrbsPainter(
                    phase: t,
                    isDark: isDark,
                    accentHero: widget.accentHero,
                  ),
                );
              },
            ),
          ),
        ),
        Positioned.fill(child: widget.child),
      ],
    );
  }
}

class _AuroraOrbsPainter extends CustomPainter {
  _AuroraOrbsPainter({
    required this.phase,
    required this.isDark,
    required this.accentHero,
  });

  final double phase;
  final bool isDark;
  final bool accentHero;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final orbs = [
      (
        Offset(
          w * (0.18 + 0.08 * math.sin(phase)),
          h * (0.12 + 0.04 * math.cos(phase)),
        ),
        w * (accentHero ? 0.58 : 0.48),
        isDark
            ? const Color(0xFF1D4ED8).withOpacity(0.28)
            : const Color(0xFF60B5FF).withOpacity(accentHero ? 0.34 : 0.24),
      ),
      (
        Offset(
          w * (0.85 + 0.06 * math.cos(phase * 0.8)),
          h * (0.28 + 0.05 * math.sin(phase * 0.9)),
        ),
        w * 0.46,
        isDark
            ? const Color(0xFF6366F1).withOpacity(0.20)
            : const Color(0xFF818CF8).withOpacity(0.18),
      ),
      (
        Offset(
          w * (0.25 + 0.07 * math.cos(phase * 0.7)),
          h * (0.78 + 0.05 * math.sin(phase * 0.6)),
        ),
        w * 0.52,
        isDark
            ? const Color(0xFF0EA5E9).withOpacity(0.16)
            : const Color(0xFF38BDF8).withOpacity(0.16),
      ),
      (
        Offset(
          w * (0.82 + 0.05 * math.sin(phase * 1.1)),
          h * (0.86 + 0.04 * math.cos(phase)),
        ),
        w * 0.40,
        isDark
            ? const Color(0xFFF59E0B).withOpacity(0.10)
            : const Color(0xFFFBBF24).withOpacity(0.14),
      ),
    ];

    for (final (center, radius, color) in orbs) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withOpacity(0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraOrbsPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.isDark != isDark ||
      oldDelegate.accentHero != accentHero;
}

/// Core Liquid Glass container with frosted blur, specular rim & soft depth.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.blur = 20,
    this.padding,
    this.margin,
    this.tintColor,
    this.elevated = true,
    this.enableBlur = true,
  });

  final Widget child;
  final double borderRadius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? tintColor;
  final bool elevated;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);

    final baseFillTop = tintColor != null
        ? tintColor!.withOpacity(isDark ? 0.24 : 0.18)
        : (isDark
            ? Colors.white.withOpacity(0.11)
            : Colors.white.withOpacity(0.76));
    final baseFillBottom = tintColor != null
        ? tintColor!.withOpacity(isDark ? 0.12 : 0.08)
        : (isDark
            ? Colors.white.withOpacity(0.05)
            : Colors.white.withOpacity(0.48));

    final borderTop = isDark
        ? Colors.white.withOpacity(0.24)
        : Colors.white.withOpacity(0.92);
    final borderBottom = tintColor != null
        ? tintColor!.withOpacity(isDark ? 0.30 : 0.26)
        : (isDark
            ? const Color(0xFF60A5FA).withOpacity(0.18)
            : const Color(0xFF93C5FD).withOpacity(0.32));

    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [baseFillTop, baseFillBottom],
        ),
        border: Border.all(
          width: 1.15,
          color: borderTop,
        ),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.28, 1.0],
          colors: [
            Colors.white.withOpacity(isDark ? 0.12 : 0.42),
            Colors.white.withOpacity(0.0),
            borderBottom.withOpacity(0.08),
          ],
        ),
      ),
      child: child,
    );

    if (enableBlur && blur > 0) {
      content = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: content,
        ),
      );
    } else {
      content = ClipRRect(borderRadius: radius, child: content);
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withOpacity(0.34)
                      : const Color(0xFF1E40AF).withOpacity(0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                  spreadRadius: -4,
                ),
                BoxShadow(
                  color: isDark
                      ? Colors.white.withOpacity(0.04)
                      : Colors.white.withOpacity(0.70),
                  blurRadius: 1,
                  offset: const Offset(0, -0.5),
                ),
              ]
            : null,
      ),
      child: content,
    );
  }
}

/// Spring-animated pressable Liquid Glass button with light haptic feedback.
class LiquidGlassButton extends StatefulWidget {
  const LiquidGlassButton({
    super.key,
    required this.onTap,
    required this.child,
    this.borderRadius = 20,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    this.tintColor,
    this.filled = false,
    this.blur = 16,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final Color? tintColor;
  final bool filled;
  final double blur;

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton> {
  bool _pressed = false;

  void _handleDown(TapDownDetails _) {
    if (widget.onTap == null) return;
    setState(() => _pressed = true);
  }

  void _handleUp(TapUpDetails _) {
    if (_pressed) setState(() => _pressed = false);
  }

  void _handleCancel() {
    if (_pressed) setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.tintColor ?? AppColors.primary;
    final radius = BorderRadius.circular(widget.borderRadius);

    return GestureDetector(
      onTapDown: _handleDown,
      onTapUp: _handleUp,
      onTapCancel: _handleCancel,
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        child: widget.filled
            ? Container(
                padding: widget.padding,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(accent, Colors.white, 0.22)!,
                      accent,
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.42),
                    width: 1.1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withOpacity(0.32),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                      spreadRadius: -3,
                    ),
                  ],
                ),
                child: widget.child,
              )
            : LiquidGlassSurface(
                borderRadius: widget.borderRadius,
                padding: widget.padding,
                tintColor: widget.tintColor,
                blur: widget.blur,
                child: widget.child,
              ),
      ),
    );
  }
}

/// Lightweight translucent glass pill for tags, phonetics, and quick toggles.
class LiquidGlassPill extends StatelessWidget {
  const LiquidGlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.tintColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? tintColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final pill = LiquidGlassSurface(
      borderRadius: 999,
      blur: 14,
      elevated: false,
      tintColor: tintColor,
      padding: padding,
      child: child,
    );
    if (onTap == null) return pill;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap!();
      },
      child: pill,
    );
  }
}

/// Light-weight page header replacing the heavy solid BlueHeader.
class LiquidGlassHeader extends StatelessWidget {
  const LiquidGlassHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: isDark ? AppColors.darkText : AppColors.lightText,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.darkSubText
                          : AppColors.lightSubText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class LiquidNavItem {
  const LiquidNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Floating iOS-26-inspired Liquid Glass bottom navigation capsule.
class LiquidGlassNavBar extends StatelessWidget {
  const LiquidGlassNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<LiquidNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(12, bottomInset + 6)),
      child: LiquidGlassSurface(
        borderRadius: 30,
        blur: 24,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: SizedBox(
          height: 58,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth / items.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    left: itemWidth * currentIndex + 2,
                    top: 2,
                    bottom: 2,
                    width: itemWidth - 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  AppColors.primaryLight.withOpacity(0.28),
                                  AppColors.primary.withOpacity(0.16),
                                ]
                              : [
                                  AppColors.primary.withOpacity(0.18),
                                  AppColors.primaryLight.withOpacity(0.10),
                                ],
                        ),
                        border: Border.all(
                          color: isDark
                              ? AppColors.primaryLight.withOpacity(0.35)
                              : Colors.white.withOpacity(0.85),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(items.length, (index) {
                      final item = items[index];
                      final selected = index == currentIndex;
                      final activeColor =
                          isDark ? AppColors.primaryLight : AppColors.primary;
                      final inactiveColor = isDark
                          ? AppColors.darkSubText
                          : AppColors.lightSubText;

                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (index != currentIndex) {
                              HapticFeedback.selectionClick();
                              onTap(index);
                            }
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: selected ? 1.1 : 1.0,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutBack,
                                child: Icon(
                                  selected ? item.activeIcon : item.icon,
                                  size: 22,
                                  color: selected ? activeColor : inactiveColor,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected ? activeColor : inactiveColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
