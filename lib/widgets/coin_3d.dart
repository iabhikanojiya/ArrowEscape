import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'game_star.dart';

/// A solid gold coin with a real edge, seen at [angle] (radians) as it turns
/// around its upright axis.
class Coin3D extends StatelessWidget {
  /// Turned just enough to show the coin's thickness.
  static const double restAngle = 0.5;

  final double size;
  final double angle;

  /// Dims the coin, for rewards that can't be reached yet.
  final double opacity;

  const Coin3D({
    super.key,
    required this.size,
    this.angle = restAngle,
    this.opacity = 1,
  });

  @override
  Widget build(BuildContext context) {
    final coin = CustomPaint(
      size: Size.square(size),
      painter: _CoinPainter(angle),
    );
    return opacity == 1 ? coin : Opacity(opacity: opacity, child: coin);
  }
}

class _CoinPainter extends CustomPainter {
  final double angle;

  const _CoinPainter(this.angle);

  @override
  void paint(Canvas canvas, Size size) =>
      paintCoin3D(canvas, size.center(Offset.zero), size.height, angle);

  @override
  bool shouldRepaint(_CoinPainter old) => old.angle != angle;
}

final Path _emblem = starPath(0.5);

/// Paints a coin [size] tall around [center]. Shared by [Coin3D] and the
/// coins that fly to the counter.
void paintCoin3D(Canvas canvas, Offset center, double size, double angle) {
  final r = size * 0.47;
  final turn = math.cos(angle);
  final width = turn.abs();
  // Half the thickness, towards the face we can see.
  final shift = r * 0.17 * math.sin(angle) * (turn < 0 ? -1 : 1);

  canvas.save();
  canvas.translate(center.dx, center.dy);

  // The edge: everything the disc sweeps between its back and its front.
  Rect disc(double x, double radius) => Rect.fromCenter(
    center: Offset(x, 0),
    width: radius * 2 * width,
    height: radius * 2,
  );
  final body = Rect.fromCircle(center: Offset.zero, radius: r);
  final edge = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFFD98B12),
        Color(0xFFFFD765),
        Color(0xFFC57A0A),
        Color(0xFF8A4C00),
      ],
      stops: [0, 0.28, 0.6, 1],
    ).createShader(body);
  canvas.drawOval(disc(-shift, r), edge);
  canvas.drawRect(Rect.fromLTRB(-shift.abs(), -r, shift.abs(), r), edge);
  canvas.drawOval(disc(shift, r), edge);
  if (size >= 22 && shift.abs() > r * 0.05) {
    // Milled ridges.
    final ridge = Paint()
      ..color = const Color(0x668A4C00)
      ..strokeWidth = size * 0.018;
    final side = shift > 0 ? -1.0 : 1.0;
    for (var i = -5; i <= 5; i++) {
      final a = i * math.pi / 13;
      final x = side * r * width * math.cos(a);
      final y = r * math.sin(a);
      canvas.drawLine(Offset(x - shift, y), Offset(x + shift, y), ridge);
    }
  }

  if (width > 0.04) {
    canvas.translate(shift, 0);
    canvas.scale(width, 1);
    // Raised rim.
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF3B0), Color(0xFFFFC733), Color(0xFFE0900F)],
        ).createShader(body),
    );
    // Sunken face: lit from below, the opposite of the rim.
    canvas.drawCircle(
      Offset.zero,
      r * 0.78,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFDE8E10), Color(0xFFFFB923), Color(0xFFFFDC6B)],
        ).createShader(body),
    );
    // Embossed star.
    canvas.save();
    canvas.scale(r * 1.12);
    canvas.translate(0.03, 0.05);
    canvas.drawPath(_emblem, Paint()..color = const Color(0xFFAD6500));
    canvas.translate(-0.05, -0.08);
    canvas.drawPath(_emblem, Paint()..color = const Color(0xFFFFF0A8));
    canvas.restore();
    // A band of light that slides over the face as the coin turns.
    canvas.clipPath(Path()..addOval(body));
    final x = math.sin(angle) * r * 1.1 - r * 0.45;
    canvas.drawPath(
      Path()
        ..moveTo(x, -r)
        ..lineTo(x + r * 0.42, -r)
        ..lineTo(x - r * 0.18, r)
        ..lineTo(x - r * 0.6, r)
        ..close(),
      Paint()..color = const Color(0x40FFFFFF),
    );
  }
  canvas.restore();
}

/// Two piles of coins with one more leaning against them.
class CoinStack extends StatelessWidget {
  final double size;

  const CoinStack({super.key, required this.size});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _CoinStackPainter());
}

class _CoinStackPainter extends CustomPainter {
  const _CoinStackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final coin = w * 0.52;
    final step = coin * 0.215;
    for (var i = 0; i < 4; i++) {
      _lying(
        canvas,
        Offset(w * (i.isEven ? 0.65 : 0.67), w * 0.66 - i * step),
        coin,
      );
    }
    for (var i = 0; i < 3; i++) {
      _lying(
        canvas,
        Offset(w * (i.isEven ? 0.30 : 0.32), w * 0.80 - i * step),
        coin,
      );
    }
    paintCoin3D(canvas, Offset(w * 0.71, w * 0.74), w * 0.46, -0.35);
  }

  /// A coin lying flat, seen from slightly above.
  void _lying(Canvas canvas, Offset center, double width) {
    final height = width * 0.40;
    final thick = width * 0.19;
    final top = Rect.fromCenter(center: center, width: width, height: height);
    final edge = Path()
      ..moveTo(top.left, center.dy)
      ..lineTo(top.left, center.dy + thick)
      ..arcTo(top.translate(0, thick), math.pi, -math.pi, false)
      ..lineTo(top.right, center.dy)
      ..close();
    canvas.drawPath(
      edge,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFFB56A05),
            Color(0xFFFFD25A),
            Color(0xFFE39412),
            Color(0xFF8A4C00),
          ],
          stops: [0, 0.3, 0.6, 1],
        ).createShader(top),
    );
    final ridge = Paint()
      ..color = const Color(0x558A4C00)
      ..strokeWidth = width * 0.02;
    for (var i = 1; i < 9; i++) {
      final a = math.pi * i / 9;
      final x = center.dx - math.cos(a) * width / 2;
      final y = center.dy + math.sin(a) * height / 2;
      canvas.drawLine(Offset(x, y + thick * 0.2), Offset(x, y + thick), ridge);
    }
    canvas.drawOval(top, Paint()..color = const Color(0xFFFFE07A));
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: width * 0.76,
        height: height * 0.72,
      ),
      Paint()..color = const Color(0xFFF5AC24),
    );
  }

  @override
  bool shouldRepaint(_CoinStackPainter old) => false;
}
