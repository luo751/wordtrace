import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';

/// Cached static aurora mesh background wrapped in RepaintBoundary.
/// Renders once onto a GPU texture so scrolling and interactions stay locked at 120Hz.
class LiquidAuroraBackground extends StatelessWidget {
  const LiquidAuroraBackground({
    super.key,
    required this.child,
    this.accentHero = false,
  });

  final Widget child;
  final bool accentHero;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgTop = isDark ? const Color(0xFF0A1222) : const Color(0xFFEAF3FF);
    final bgMid = isDark ? const Color(0xFF0F1B33) : const Color(0xFFF3F8FF);
    final bgBot = isDark ? const Color(0xFF0B1426) : const Color(0xFFF8FBFF);

    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [bgTop, bgMid, bgBot],
                ),
              ),
              child: CustomPaint(
                painter: _AuroraOrbsPainter(
                  isDark: isDark,
                  accentHero: accentHero,
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _AuroraOrbsPainter extends CustomPainter {
  const _AuroraOrbsPainter({
    required this.isDark,
    required this.accentHero,
  });

  final bool isDark;
  final bool accentHero;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final orbs = [
      (
        Offset(w * 0.18, h * 0.12),
        w * (accentHero ? 0.58 : 0.48),
        isDark
            ? const Color(0xFF1D4ED8).withOpacity(0.28)
            : const Color(0xFF60B5FF).withOpacity(accentHero ? 0.34 : 0.24),
      ),
      (
        Offset(w * 0.86, h * 0.28),
        w * 0.46,
        isDark
            ? const Color(0xFF6366F1).withOpacity(0.20)
            : const Color(0xFF818CF8).withOpacity(0.18),
      ),
      (
        Offset(w * 0.24, h * 0.78),
        w * 0.52,
        isDark
            ? const Color(0xFF0EA5E9).withOpacity(0.16)
            : const Color(0xFF38BDF8).withOpacity(0.16),
      ),
      (
        Offset(w * 0.82, h * 0.86),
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
      oldDelegate.isDark != isDark || oldDelegate.accentHero != accentHero;
}

/// High-performance Liquid Glass container.
///
/// Uses optical multi-layer glass simulation (translucent gradient + top specular sheen
/// + luminous rim border) by default so scrolling lists and cards stay 120Hz silky smooth.
/// Real-time BackdropFilter blur is opt-in ([enableBlur: true]) for floating overlays only.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.blur = 14,
    this.padding,
    this.margin,
    this.tintColor,
    this.elevated = true,
    this.enableBlur = false,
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

    // Slightly higher opacity when real-time blur is off for crisp frosted-glass readability
    final baseFillTop = tintColor != null
        ? tintColor!.withOpacity(isDark ? 0.24 : (enableBlur ? 0.18 : 0.16))
        : (isDark
            ? Colors.white.withOpacity(enableBlur ? 0.11 : 0.10)
            : Colors.white.withOpacity(enableBlur ? 0.74 : 0.84));
    final baseFillBottom = tintColor != null
        ? tintColor!.withOpacity(isDark ? 0.12 : (enableBlur ? 0.08 : 0.07))
        : (isDark
            ? Colors.white.withOpacity(enableBlur ? 0.05 : 0.055)
            : Colors.white.withOpacity(enableBlur ? 0.50 : 0.64));

    final borderTop = isDark
        ? Colors.white.withOpacity(0.22)
        : Colors.white.withOpacity(0.95);
    final borderBottom = tintColor != null
        ? tintColor!.withOpacity(isDark ? 0.28 : 0.24)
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
          stops: const [0.0, 0.26, 1.0],
          colors: [
            Colors.white.withOpacity(isDark ? 0.12 : 0.46),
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
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withOpacity(0.30)
                      : const Color(0xFF1E40AF).withOpacity(0.07),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                  spreadRadius: -4,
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
    this.blur = 14,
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
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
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
                      color: accent.withOpacity(0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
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
                enableBlur: false,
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
      elevated: false,
      enableBlur: false,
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

/// Smooth, elegant page transition route with subtle fade + slide + scale.
class LiquidPageRoute<T> extends PageRouteBuilder<T> {
  LiquidPageRoute({required WidgetBuilder builder})
      : super(
          transitionDuration: const Duration(milliseconds: 300),
          reverseTransitionDuration: const Duration(milliseconds: 240),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutQuart,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.045),
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
                  child: child,
                ),
              ),
            );
          },
        );
}

/// Floating iOS-26-inspired optical Liquid Glass bottom navigation capsule.
/// Zero real-time BackdropFilter overhead so scrolling lists stay locked at peak Hz.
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

    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(12, bottomInset + 6)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xE813223A), Color(0xEC0C1729)]
                  : const [Color(0xF0FFFFFF), Color(0xE8EEF6FF)],
            ),
            border: Border.all(
              width: 1.15,
              color: isDark
                  ? Colors.white.withOpacity(0.18)
                  : Colors.white.withOpacity(0.96),
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withOpacity(0.36)
                    : const Color(0xFF1E40AF).withOpacity(0.09),
                blurRadius: 16,
                offset: const Offset(0, 6),
                spreadRadius: -4,
              ),
            ],
          ),
          child: SizedBox(
            height: 56,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / items.length;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutQuart,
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
                                    AppColors.primary.withOpacity(0.16),
                                    AppColors.primaryLight.withOpacity(0.09),
                                  ],
                          ),
                          border: Border.all(
                            color: isDark
                                ? AppColors.primaryLight.withOpacity(0.35)
                                : Colors.white.withOpacity(0.9),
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
                                  scale: selected ? 1.08 : 1.0,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutQuart,
                                  child: Icon(
                                    selected ? item.activeIcon : item.icon,
                                    size: 22,
                                    color: selected ? activeColor : inactiveColor,
                                  ),
                                ),
                                const SizedBox(height: 2.5),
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
      ),
    );
  }
}
