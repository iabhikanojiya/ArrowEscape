import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Indigo sky with soft rays of light. The rays are
/// painted once and only rotated, so this costs very little.
class GameBackground extends StatelessWidget {
  /// Slowly turns the rays. Off where the player needs a calm screen.
  final bool turning;

  /// Brightness of the rays and the round glow behind them, 0 to 1.
  final double glow;

  const GameBackground({super.key, this.turning = false, this.glow = 1});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7D6BF5), Color(0xFF6C86FA), Color(0xFF4456DC)],
          stops: [0, 0.5, 1],
        ),
      ),
      child: LayoutBuilder(
        builder: (_, box) {
          final radius = box.maxHeight * 0.85;
          return ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: box.maxWidth / 2 - radius,
                  top: box.maxHeight * 0.40 - radius,
                  width: radius * 2,
                  height: radius * 2,
                  child: AmbientLoop(
                    period: const Duration(seconds: 90),
                    active: turning,
                    builder: (_, loop) => RotationTransition(
                      turns: loop,
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _RaysPainter(glow)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RaysPainter extends CustomPainter {
  final double glow;

  const _RaysPainter(this.glow);

  Color _white(int alpha) =>
      Colors.white.withAlpha((alpha * glow).round());

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    final bounds = Rect.fromCircle(center: center, radius: r);
    const count = 14;
    final rays = Path();
    for (var i = 0; i < count; i++) {
      rays
        ..moveTo(center.dx, center.dy)
        ..arcTo(bounds, i * 2 * math.pi / count, math.pi / count, false)
        ..close();
    }
    canvas.drawPath(
      rays,
      Paint()
        ..shader = RadialGradient(
          colors: [_white(0x17), _white(0x09), _white(0)],
          stops: const [0, 0.6, 1],
        ).createShader(bounds),
    );
    canvas.drawCircle(
      center,
      r * 0.5,
      Paint()
        ..shader = RadialGradient(
          colors: [_white(0x2E), _white(0)],
        ).createShader(Rect.fromCircle(center: center, radius: r * 0.5)),
    );
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.glow != glow;
}
