import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Indigo sky with soft rays of light. The rays are
/// painted once and only rotated, so this costs very little.
class GameBackground extends StatelessWidget {
  /// Slowly turns the rays. Off where the player needs a calm screen.
  final bool turning;

  const GameBackground({super.key, this.turning = false});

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
                      child: const RepaintBoundary(
                        child: CustomPaint(painter: _RaysPainter()),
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
  const _RaysPainter();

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
        ..shader = const RadialGradient(
          colors: [Color(0x17FFFFFF), Color(0x09FFFFFF), Color(0x00FFFFFF)],
          stops: [0, 0.6, 1],
        ).createShader(bounds),
    );
    canvas.drawCircle(
      center,
      r * 0.5,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x2EFFFFFF), Color(0x00FFFFFF)],
        ).createShader(Rect.fromCircle(center: center, radius: r * 0.5)),
    );
  }

  @override
  bool shouldRepaint(_RaysPainter old) => false;
}
