import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Outline of a five-pointed star around the origin, one point up.
Path starPath(double radius, {double inner = 0.5}) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final p = _corner(i, radius, inner);
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path..close();
}

Offset _corner(int i, double radius, double inner) {
  final a = -math.pi / 2 + i * math.pi / 5;
  final d = i.isEven ? radius : radius * inner;
  return Offset(math.cos(a) * d, math.sin(a) * d);
}

/// Paints a solid gold star with bevelled faces around the origin, or the
/// empty slot it belongs in. [size] is its full width. [onLight] gives the slot
/// soft colours for pale surfaces.
void paintStar3D(
  Canvas canvas,
  double size, {
  required bool earned,
  bool onLight = false,
}) {
  final r = size * 0.42;
  final outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  void solid(double dy, double grow, Color color) {
    canvas.save();
    canvas.translate(0, dy);
    final path = starPath(r);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      outline
        ..color = color
        ..strokeWidth = grow,
    );
    canvas.restore();
  }

  if (!earned) {
    solid(0, r * 0.42, Color(onLight ? 0xFF93A6DE : 0xFF3A3FA8));
    solid(r * 0.06, r * 0.18, Color(onLight ? 0xFFAFBFEC : 0xFF2B2F8A));
    return;
  }
  solid(r * 0.16, r * 0.42, const Color(0xFFA85A00));
  solid(0, r * 0.42, const Color(0xFFFFB31F));
  // Two facets per point: the left one catches the light.
  for (var i = 0; i < 10; i++) {
    final a = _corner(i, r, 0.5), b = _corner(i + 1, r, 0.5);
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close(),
      Paint()
        ..color = i.isOdd ? const Color(0xFFFFF0A0) : const Color(0xFFFFC93A),
    );
  }
}

class GameStar extends StatelessWidget {
  final double size;
  final bool earned;
  final bool onLight;

  const GameStar({
    super.key,
    required this.size,
    required this.earned,
    this.onLight = false,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _StarPainter(earned, onLight),
  );
}

class _StarPainter extends CustomPainter {
  final bool earned;
  final bool onLight;

  const _StarPainter(this.earned, this.onLight);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height * 0.52);
    paintStar3D(canvas, size.width, earned: earned, onLight: onLight);
  }

  @override
  bool shouldRepaint(_StarPainter old) => 
      old.earned != earned || old.onLight != onLight;
}
