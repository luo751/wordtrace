import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../models.dart';
import '../services/speech_service.dart';

/// True 3D unlimited-360° rotating Word Globe with a crystal icosahedron core.
///
/// - Uses incremental 3x3 rotation matrix multiplication so users can spin
///   infinitely in ANY direction (up, down, left, right, diagonal) with zero
///   gimbal lock or angle clamping.
/// - Supports seamless launch zoom-in via [launchProgress] (0.0 -> 1.0):
///   starts at icon scale spinning continuously, smoothly zooms to 1.0 matching
///   the exact home position/size, then reveals surrounding words and coasts to
///   a 0% CPU/GPU idle sleep after a few seconds until touched again.
class WordConstellation extends StatefulWidget {
  const WordConstellation({
    super.key,
    required this.words,
    required this.onTapWord,
    required this.onRefresh,
    this.launchProgress = 1.0,
    this.isLaunching = false,
  });

  final List<WordEntry> words;
  final ValueChanged<WordEntry> onTapWord;
  final VoidCallback onRefresh;

  /// 0.0 (icon scale during launch) -> 1.0 (full home scale).
  final double launchProgress;

  /// While true, the 3D crystal spins continuously without coasting to a stop.
  final bool isLaunching;

  @override
  State<WordConstellation> createState() => _WordConstellationState();
}

class _WordConstellationState extends State<WordConstellation>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ticker;

  // Incremental 3x3 orthogonal rotation matrix (unlimited 360° in all axes)
  _Mat3 _rot = _Mat3.fromEuler(0.32, 0.48);
  double _velX = 0.0025;
  double _velY = 0.016;
  bool _dragging = false;
  int _coastFrames = 0;
  int _orthoCounter = 0;
  static const int _maxCoastFrames = 210; // ~3s gentle spin then 0% GPU sleep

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
        if ((verts[i] - verts[j]).length < 1.15) {
          edges.add((i, j));
        }
      }
    }
    return edges;
  }

  List<_Vec3> _spherePoints(int n) {
    if (n <= 0) return const [];
    final goldenAngle = math.pi * (3 - math.sqrt(5));
    return List<_Vec3>.generate(n, (i) {
      final y = 1 - (i / math.max(1, n - 1)) * 2;
      final radius = math.sqrt(math.max(0.0, 1 - y * y));
      final theta = goldenAngle * i;
      return _Vec3(
        math.cos(theta) * radius,
        y * 0.84,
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
    _wakeUp(vy: 0.018, vx: 0.003);
  }

  @override
  void didUpdateWidget(covariant WordConstellation oldWidget) {
    super.didUpdateWidget(oldWidget);
    // When launch finishes, reset coast timer so it smoothly spins a few more seconds then sleeps
    if (oldWidget.isLaunching && !widget.isLaunching) {
      _coastFrames = 0;
      _wakeUp(vy: 0.012, vx: 0.0015);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _ticker.isAnimating) {
      _ticker.stop();
    }
  }

  void _wakeUp({double? vy, double? vx}) {
    _coastFrames = 0;
    if (vy != null) _velY = vy;
    if (vx != null) _velX = vx;
    if (!_ticker.isAnimating) {
      _ticker.repeat();
    }
  }

  void _applyIncrementalRotation(double dRotX, double dRotY) {
    // Left-multiply incremental world-space rotation -> unlimited 360° in every direction!
    final delta = _Mat3.fromEuler(dRotX, dRotY);
    _rot = delta.multiply(_rot);
    _orthoCounter++;
    if (_orthoCounter >= 60) {
      _orthoCounter = 0;
      _rot = _rot.orthonormalized();
    }
  }

  void _onTick() {
    if (_dragging) return;

    if (widget.isLaunching) {
      // Continuous smooth spin during app startup zoom-in
      setState(() {
        _applyIncrementalRotation(0.004, 0.022);
      });
      return;
    }

    _coastFrames++;
    final nextY = _velY * 0.972;
    final nextX = _velX * 0.972;

    if ((nextY.abs() < 0.0003 && nextX.abs() < 0.0003) ||
        _coastFrames >= _maxCoastFrames) {
      _velY = 0;
      _velX = 0;
      _ticker.stop(); // 0% CPU/GPU idle sleep
      return;
    }

    setState(() {
      _applyIncrementalRotation(nextX, nextY);
      _velY = nextY;
      _velX = nextX;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? const Color(0xFF7CC4FF) : const Color(0xFF1D4ED8);
    final accent = isDark ? const Color(0xFF38BDF8) : const Color(0xFF2563EB);

    final p = widget.launchProgress.clamp(0.0, 1.0);
    // Smooth zoom from Android splash icon scale (0.42) to exact 1.0 home scale
    final modelScale = 0.42 + 0.58 * p;
    // Surrounding words gracefully expand & fade in as the 3D crystal settles
    final wordsOpacity = ((p - 0.58) / 0.42).clamp(0.0, 1.0);
    final wordRadialSpread = 0.58 + 0.42 * Curves.easeOutCubic.transform(wordsOpacity);

    final media = MediaQuery.of(context);
    final screenCenter = Offset(media.size.width * 0.5, media.size.height * 0.5);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final homeCenter = Offset(w * 0.5, h * 0.48);

        // Approximate widget top-left in screen coordinates (left=16, top=safeTop+58)
        // so at p=0.0 the 3D crystal sits at exact screen center (0 jump from OS splash!)
        final estTopLeft = Offset(16.0, media.padding.top + 58.0);
        final screenCenterInLocal = screenCenter - estTopLeft;
        final center = Offset.lerp(screenCenterInLocal, homeCenter, p)!;

        final baseRadius = math.min(w, h) * 0.40;
        final globeRadius = baseRadius * modelScale;
        final coreRadius = globeRadius * 0.48;

        final wordNodes = _spherePoints(widget.words.length);
        final projectedWords = <({
          WordEntry entry,
          Offset pos,
          double depth,
        })>[];

        if (wordsOpacity > 0.01) {
          for (int i = 0; i < widget.words.length; i++) {
            final r = _rot.transform(wordNodes[i]);
            final perspective = 2.6 / (2.6 - r.z);
            final px = center.dx + r.x * globeRadius * wordRadialSpread * perspective;
            final py = center.dy + r.y * globeRadius * wordRadialSpread * perspective;
            projectedWords.add((
              entry: widget.words[i],
              pos: Offset(px, py),
              depth: r.z,
            ));
          }
          projectedWords.sort((a, b) => a.depth.compareTo(b.depth));
        }

        final projectedCore = _icoVerts.map((v) {
          final r = _rot.transform(v);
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
          onPanStart: widget.isLaunching
              ? null
              : (_) {
                  _dragging = true;
                  _ticker.stop();
                },
          onPanUpdate: widget.isLaunching
              ? null
              : (details) {
                  final dY = details.delta.dx * 0.0095;
                  final dX = -details.delta.dy * 0.0095;
                  setState(() {
                    _applyIncrementalRotation(dX, dY);
                    _velY = (details.delta.dx * 0.0065).clamp(-0.09, 0.09);
                    _velX = (-details.delta.dy * 0.0065).clamp(-0.09, 0.09);
                  });
                },
          onPanEnd: widget.isLaunching
              ? null
              : (_) {
                  _dragging = false;
                  _wakeUp();
                },
          onPanCancel: widget.isLaunching
              ? null
              : () {
                  _dragging = false;
                  _wakeUp();
                },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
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
                    wordsOpacity: wordsOpacity,
                  ),
                ),
              ),

              if (wordsOpacity > 0.01)
                for (final item in projectedWords)
                  Builder(
                    builder: (_) {
                      final norm = ((item.depth + 1) / 2).clamp(0.0, 1.0);
                      final fontSize = 12.5 + norm * 9.5;
                      final opacity = (0.28 + norm * 0.72) * wordsOpacity;
                      return Positioned(
                        left:
                            (item.pos.dx - 70).clamp(0.0, math.max(0.0, w - 140)),
                        top:
                            (item.pos.dy - 16).clamp(0.0, math.max(0.0, h - 32)),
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
                              fontWeight: norm > 0.65
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              letterSpacing: -0.25,
                              color: primary.withOpacity(opacity),
                            ),
                          ),
                        ),
                      );
                    },
                  ),

              if (wordsOpacity > 0.2)
                Positioned(
                  left: 2,
                  bottom: 0,
                  child: Opacity(
                    opacity: wordsOpacity,
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _wakeUp(vy: 0.022, vx: 0.004);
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
                              color: isDark
                                  ? AppColors.primaryLight
                                  : AppColors.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '任意 360° 旋转 · 点此换词',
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

  double dot(_Vec3 o) => x * o.x + y * o.y + z * o.z;

  _Vec3 cross(_Vec3 o) => _Vec3(
        y * o.z - z * o.y,
        z * o.x - x * o.z,
        x * o.y - y * o.x,
      );

  _Vec3 operator -(_Vec3 o) => _Vec3(x - o.x, y - o.y, z - o.z);
  _Vec3 operator *(double s) => _Vec3(x * s, y * s, z * s);
}

/// 3x3 orthogonal rotation matrix supporting true unlimited 360° incremental spin.
class _Mat3 {
  const _Mat3(
    this.m00,
    this.m01,
    this.m02,
    this.m10,
    this.m11,
    this.m12,
    this.m20,
    this.m21,
    this.m22,
  );

  final double m00, m01, m02;
  final double m10, m11, m12;
  final double m20, m21, m22;

  factory _Mat3.fromEuler(double rx, double ry) {
    final cx = math.cos(rx), sx = math.sin(rx);
    final cy = math.cos(ry), sy = math.sin(ry);
    // R = Rx * Ry
    return _Mat3(
      cy,
      0,
      sy,
      sx * sy,
      cx,
      -sx * cy,
      -cx * sy,
      sx,
      cx * cy,
    );
  }

  _Mat3 multiply(_Mat3 b) {
    return _Mat3(
      m00 * b.m00 + m01 * b.m10 + m02 * b.m20,
      m00 * b.m01 + m01 * b.m11 + m02 * b.m21,
      m00 * b.m02 + m01 * b.m12 + m02 * b.m22,
      m10 * b.m00 + m11 * b.m10 + m12 * b.m20,
      m10 * b.m01 + m11 * b.m11 + m12 * b.m21,
      m10 * b.m02 + m11 * b.m12 + m12 * b.m22,
      m20 * b.m00 + m21 * b.m10 + m22 * b.m20,
      m20 * b.m01 + m21 * b.m11 + m22 * b.m21,
      m20 * b.m02 + m21 * b.m12 + m22 * b.m22,
    );
  }

  _Vec3 transform(_Vec3 v) => _Vec3(
        m00 * v.x + m01 * v.y + m02 * v.z,
        m10 * v.x + m11 * v.y + m12 * v.z,
        m20 * v.x + m21 * v.y + m22 * v.z,
      );

  _Mat3 orthonormalized() {
    final c0 = _Vec3(m00, m10, m20).normalized();
    var c1 = _Vec3(m01, m11, m21);
    c1 = (c1 - c0 * c0.dot(c1)).normalized();
    final c2 = c0.cross(c1).normalized();
    return _Mat3(c0.x, c1.x, c2.x, c0.y, c1.y, c2.y, c0.z, c1.z, c2.z);
  }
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
    required this.wordsOpacity,
  });

  final Offset center;
  final double globeRadius;
  final List<(Offset, double)> corePoints;
  final List<(int, int)> coreEdges;
  final List<(Offset, double)> wordPoints;
  final Color accent;
  final bool isDark;
  final double wordsOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    final coreGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withOpacity(isDark ? 0.26 : 0.20),
          accent.withOpacity(0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: center, radius: globeRadius * 0.78),
      );
    canvas.drawCircle(center, globeRadius * 0.78, coreGlow);

    canvas.drawCircle(
      center,
      globeRadius * 0.96,
      Paint()
        ..color = accent.withOpacity((isDark ? 0.12 : 0.10) * wordsOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    if (wordsOpacity > 0.01) {
      final linkPaint = Paint()..strokeWidth = 0.85;
      for (int i = 0; i < wordPoints.length; i++) {
        final (p1, z1) = wordPoints[i];
        for (int j = i + 1; j < wordPoints.length; j++) {
          final (p2, z2) = wordPoints[j];
          if ((p1 - p2).distance < globeRadius * 1.15) {
            final depthAlpha = (((z1 + z2) * 0.25 + 0.5).clamp(0.15, 1.0)) *
                (isDark ? 0.14 : 0.13) *
                wordsOpacity;
            linkPaint.color = accent.withOpacity(depthAlpha);
            canvas.drawLine(p1, p2, linkPaint);
          }
        }
      }
    }

    final edgePaint = Paint()..strokeCap = StrokeCap.round;
    for (final (a, b) in coreEdges) {
      final (pa, za) = corePoints[a];
      final (pb, zb) = corePoints[b];
      final frontness = (((za + zb) * 0.5 + 1) * 0.5).clamp(0.0, 1.0);
      edgePaint
        ..color = accent.withOpacity(0.18 + frontness * (isDark ? 0.62 : 0.48))
        ..strokeWidth = 1.0 + frontness * 1.0;
      canvas.drawLine(pa, pb, edgePaint);
    }

    final dotPaint = Paint();
    for (final (p, z) in corePoints) {
      final frontness = ((z + 1) * 0.5).clamp(0.0, 1.0);
      dotPaint.color = accent.withOpacity(0.28 + frontness * 0.65);
      canvas.drawCircle(p, 1.6 + frontness * 1.8, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _Globe3DPainter oldDelegate) => true;
}
