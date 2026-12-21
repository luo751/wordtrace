import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../models.dart';
import '../services/speech_service.dart';

/// True 3D interactive rotating Word Globe with a translucent crystal polyhedron
/// core and Fibonacci-sphere word nodes.
/// Supports gentle auto-rotation + 360° finger drag with inertia + tap-to-preview.
class WordConstellation extends StatefulWidget {
  const WordConstellation({
    super.key,
    required this.words,
    required this.onTapWord,
    required this.onRefresh,
  });

  final List<WordEntry> words;
  final ValueChanged<WordEntry> onTapWord;
  final VoidCallback onRefresh;

  @override
  State<WordConstellation> createState() => _WordConstellationState();
}

class _WordConstellationState extends State<WordConstellation>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ticker;

  double _rotX = 0.22;
  double _rotY = 0.0;
  double _velX = 0.0;
  double _velY = 0.008;
  bool _dragging = false;
  int _idleFrames = 0;
  static const int _maxCoastFrames = 180; // ~2.5-3s gentle coast then 0% GPU sleep

  // Regular icosahedron vertices (normalized) for the inner 3D crystal model
  static final List<_Vec3> _icoVerts = _buildIcoVerts();
  static final List<(int, int)> _icoEdges = _buildIcoEdges(_icoVerts);

  static List<_Vec3> _buildIcoVerts() {
    final phi = (1 + math.sqrt(5)) / 2;
    final raw = [
      _Vec3(-1, phi, 0),
      _Vec3(1, phi, 0),
      _Vec3(-1, -phi, 0),
      _Vec3(1, -phi, 0),
      _Vec3(0, -1, phi),
      _Vec3(0, 1, phi),
      _Vec3(0, -1, -phi),
      _Vec3(0, 1, -phi),
      _Vec3(phi, 0, -1),
      _Vec3(phi, 0, 1),
      _Vec3(-phi, 0, -1),
      _Vec3(-phi, 0, 1),
    ];
    return raw.map((v) => v.normalized()).toList();
  }

  static List<(int, int)> _buildIcoEdges(List<_Vec3> verts) {
    final edges = <(int, int)>[];
    for (int i = 0; i < verts.length; i++) {
      for (int j = i + 1; j < verts.length; j++) {
        final d = (verts[i] - verts[j]).length;
        if (d < 1.15) {
          edges.add((i, j));
        }
      }
    }
    return edges;
  }

  /// Evenly distribute N words on a 3D unit sphere using Fibonacci lattice.
  List<_Vec3> _spherePoints(int n) {
    if (n <= 0) return const [];
    final goldenAngle = math.pi * (3 - math.sqrt(5));
    return List<_Vec3>.generate(n, (i) {
      final y = 1 - (i / math.max(1, n - 1)) * 2; // 1 to -1
      final radius = math.sqrt(math.max(0.0, 1 - y * y));
      final theta = goldenAngle * i;
      return _Vec3(
        math.cos(theta) * radius,
        y * 0.82,
        math.sin(theta) * radius,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_onTick);
    _wakeUp(initialSpin: 0.011);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _ticker.isAnimating) {
      _ticker.stop();
    }
  }

  void _wakeUp({double? initialSpin}) {
    _idleFrames = 0;
    if (initialSpin != null) _velY = initialSpin;
    if (!_ticker.isAnimating) {
      _ticker.repeat();
    }
  }

  void _onTick() {
    if (_dragging) return;
    _idleFrames++;
    final nextVelY = _velY * 0.965;
    final nextVelX = _velX * 0.93;

    if ((nextVelY.abs() < 0.00035 && nextVelX.abs() < 0.00035) ||
        _idleFrames >= _maxCoastFrames) {
      _velY = 0;
      _velX = 0;
      _ticker.stop(); // Enter 0% GPU/CPU idle sleep
      return;
    }

    setState(() {
      _rotY += nextVelY;
      _rotX = (_rotX + nextVelX).clamp(-1.1, 1.1);
      _velY = nextVelY;
      _velX = nextVelX;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  _Vec3 _rotate(_Vec3 p) {
    // Rotate around Y then X
    final cosY = math.cos(_rotY);
    final sinY = math.sin(_rotY);
    final x1 = p.x * cosY + p.z * sinY;
    final z1 = -p.x * sinY + p.z * cosY;

    final cosX = math.cos(_rotX);
    final sinX = math.sin(_rotX);
    final y2 = p.y * cosX - z1 * sinX;
    final z2 = p.y * sinX + z1 * cosX;
    return _Vec3(x1, y2, z2);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? const Color(0xFF7CC4FF) : const Color(0xFF1D4ED8);
    final accent = isDark ? const Color(0xFF38BDF8) : const Color(0xFF2563EB);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final center = Offset(w * 0.5, h * 0.48);
        final globeRadius = math.min(w, h) * 0.40;
        final coreRadius = globeRadius * 0.46;

        final wordNodes = _spherePoints(widget.words.length);
        final projectedWords = <({
          int idx,
          WordEntry entry,
          Offset pos,
          double depth, // -1 (back) .. +1 (front)
        })>[];

        for (int i = 0; i < widget.words.length; i++) {
          final r = _rotate(wordNodes[i]);
          final perspective = 2.6 / (2.6 - r.z);
          final px = center.dx + r.x * globeRadius * perspective;
          final py = center.dy + r.y * globeRadius * perspective;
          projectedWords.add((
            idx: i,
            entry: widget.words[i],
            pos: Offset(px, py),
            depth: r.z,
          ));
        }

        // Draw back-to-front so nearer words sit on top naturally
        projectedWords.sort((a, b) => a.depth.compareTo(b.depth));

        // Project inner 3D icosahedron crystal vertices
        final projectedCore = _icoVerts.map((v) {
          final r = _rotate(v);
          final perspective = 2.6 / (2.6 - r.z * 0.55);
          return (
            Offset(
              center.dx + r.x * coreRadius * perspective,
              center.dy + r.y * coreRadius * perspective,
            ),
            r.z,
          );
        }).toList();

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: (_) {
            _dragging = true;
            _ticker.stop();
          },
          onPanUpdate: (details) {
            setState(() {
              _rotY += details.delta.dx * 0.009;
              _rotX = (_rotX - details.delta.dy * 0.009).clamp(-1.1, 1.1);
              _velY = (details.delta.dx * 0.0065).clamp(-0.08, 0.08);
              _velX = (-details.delta.dy * 0.0065).clamp(-0.08, 0.08);
            });
          },
          onPanEnd: (_) {
            _dragging = false;
            _wakeUp();
          },
          onPanCancel: () {
            _dragging = false;
            _wakeUp();
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // 3D Crystal Icosahedron Core + Constellation Orbit Lines
              Positioned.fill(
                child: CustomPaint(
                  painter: _Globe3DPainter(
                    center: center,
                    globeRadius: globeRadius,
                    corePoints: projectedCore,
                    coreEdges: _icoEdges,
                    wordPoints: projectedWords
                        .map((e) => (e.pos, e.depth))
                        .toList(),
                    accent: accent,
                    isDark: isDark,
                  ),
                ),
              ),

              // 3D Projected Tappable Word Labels
              for (final item in projectedWords)
                Builder(
                  builder: (_) {
                    final norm = ((item.depth + 1) / 2).clamp(0.0, 1.0);
                    final fontSize = 12.5 + norm * 9.5; // 12.5 .. 22.0
                    final opacity = 0.28 + norm * 0.72;
                    return Positioned(
                      left: (item.pos.dx - 70).clamp(0.0, math.max(0.0, w - 140)),
                      top: (item.pos.dy - 16).clamp(0.0, math.max(0.0, h - 32)),
                      width: 140,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          SpeechService.speak(item.entry.word);
                          widget.onTapWord(item.entry);
                        },
                        child: Text(
                          item.entry.word,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: fontSize,
                            fontWeight:
                                norm > 0.65 ? FontWeight.w700 : FontWeight.w500,
                            letterSpacing: -0.25,
                            color: primary.withOpacity(opacity),
                          ),
                        ),
                      ),
                    );
                  },
                ),

              // Subtle bottom-left hint + refresh pill
              Positioned(
                left: 2,
                bottom: 0,
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onRefresh();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: isDark
                          ? Colors.white.withOpacity(0.07)
                          : Colors.white.withOpacity(0.62),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withOpacity(0.12)
                            : Colors.white.withOpacity(0.90),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.threed_rotation_rounded,
                          size: 13.5,
                          color:
                              isDark ? AppColors.primaryLight : AppColors.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '滑动旋转 3D 词球 · 点此换词',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.darkSubText
                                : AppColors.lightSubText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  double get length => math.sqrt(x * x + y * y + z * z);

  _Vec3 normalized() {
    final len = length;
    return len == 0 ? this : _Vec3(x / len, y / len, z / len);
  }

  _Vec3 operator -(_Vec3 other) =>
      _Vec3(x - other.x, y - other.y, z - other.z);
}

class _Globe3DPainter extends CustomPainter {
  const _Globe3DPainter({
    required this.center,
    required this.globeRadius,
    required this.corePoints,
    required this.coreEdges,
    required this.wordPoints,
    required this.accent,
    required this.isDark,
  });

  final Offset center;
  final double globeRadius;
  final List<(Offset, double)> corePoints;
  final List<(int, int)> coreEdges;
  final List<(Offset, double)> wordPoints;
  final Color accent;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    // Soft radial aura behind the 3D crystal core
    final coreGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withOpacity(isDark ? 0.24 : 0.18),
          accent.withOpacity(0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: center, radius: globeRadius * 0.72),
      );
    canvas.drawCircle(center, globeRadius * 0.72, coreGlow);

    // Subtle outer equatorial ring
    canvas.drawCircle(
      center,
      globeRadius * 0.96,
      Paint()
        ..color = accent.withOpacity(isDark ? 0.10 : 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Subtle constellation links between nearby word nodes
    final linkPaint = Paint()..strokeWidth = 0.85;
    for (int i = 0; i < wordPoints.length; i++) {
      final (p1, z1) = wordPoints[i];
      for (int j = i + 1; j < wordPoints.length; j++) {
        final (p2, z2) = wordPoints[j];
        if ((p1 - p2).distance < globeRadius * 1.15) {
          final depthAlpha = (((z1 + z2) * 0.25 + 0.5).clamp(0.15, 1.0)) *
              (isDark ? 0.14 : 0.13);
          linkPaint.color = accent.withOpacity(depthAlpha);
          canvas.drawLine(p1, p2, linkPaint);
        }
      }
    }

    // Inner 3D rotating crystal icosahedron wireframe
    final edgePaint = Paint()..strokeCap = StrokeCap.round;
    for (final (a, b) in coreEdges) {
      final (pa, za) = corePoints[a];
      final (pb, zb) = corePoints[b];
      final frontness = (((za + zb) * 0.5 + 1) * 0.5).clamp(0.0, 1.0);
      edgePaint
        ..color = accent.withOpacity(0.14 + frontness * (isDark ? 0.55 : 0.42))
        ..strokeWidth = 0.9 + frontness * 0.9;
      canvas.drawLine(pa, pb, edgePaint);
    }

    // Glowing vertices on the 3D crystal
    final dotPaint = Paint();
    for (final (p, z) in corePoints) {
      final frontness = ((z + 1) * 0.5).clamp(0.0, 1.0);
      dotPaint.color = accent.withOpacity(0.22 + frontness * 0.65);
      canvas.drawCircle(p, 1.5 + frontness * 1.6, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _Globe3DPainter oldDelegate) => true;
}

/// Seamless 3D spinning crystal splash widget shown during app startup/loading.
/// Continuously rotates until the home screen is ready, then hands off smoothly
/// to the interactive 3D Word Globe.
class SpinningCrystalSplash extends StatefulWidget {
  const SpinningCrystalSplash({
    super.key,
    required this.statusText,
  });

  final String statusText;

  @override
  State<SpinningCrystalSplash> createState() => _SpinningCrystalSplashState();
}

class _SpinningCrystalSplashState extends State<SpinningCrystalSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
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
    final accent = isDark ? const Color(0xFF60B5FF) : const Color(0xFF2563EB);
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 170,
            height: 170,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, __) {
                final angleY = _controller.value * 2 * math.pi;
                final angleX = 0.32 + 0.14 * math.sin(angleY);
                final verts = _WordConstellationState._icoVerts;
                final edges = _WordConstellationState._icoEdges;

                final cosY = math.cos(angleY);
                final sinY = math.sin(angleY);
                final cosX = math.cos(angleX);
                final sinX = math.sin(angleX);

                final center = const Offset(85, 85);
                const radius = 58.0;

                final projected = verts.map((v) {
                  final x1 = v.x * cosY + v.z * sinY;
                  final z1 = -v.x * sinY + v.z * cosY;
                  final y2 = v.y * cosX - z1 * sinX;
                  final z2 = v.y * sinX + z1 * cosX;
                  final persp = 2.6 / (2.6 - z2 * 0.55);
                  return (
                    Offset(
                      center.dx + x1 * radius * persp,
                      center.dy + y2 * radius * persp,
                    ),
                    z2,
                  );
                }).toList();

                return CustomPaint(
                  painter: _Globe3DPainter(
                    center: center,
                    globeRadius: 76,
                    corePoints: projected,
                    coreEdges: edges,
                    wordPoints: const [],
                    accent: accent,
                    isDark: isDark,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '词迹',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
              color: isDark ? AppColors.darkText : AppColors.lightText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.statusText,
            style: TextStyle(fontSize: 12.5, color: subColor),
          ),
        ],
      ),
    );
  }
}
