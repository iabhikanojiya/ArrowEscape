import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../widgets/coin_3d.dart';
import '../../widgets/game_star.dart';

/// Progress of the part of the show between [start] and [end] milliseconds.
double phase(double ms, double start, double end) =>
    ((ms - start) / (end - start)).clamp(0.0, 1.0);

/// Moments of the winning show, in milliseconds.
class VictoryTimes {
  static const double total = 2700;
  static const double firstStar = 350;
  static const double starGap = 260;
  static const double starFall = 240;
  static const double chestDrop = 1000;
  static const double chestLand = 1330;
  static const double chestOpen = 1750;
  static const double chestWide = 2050;

  static double starLands(int i) => firstStar + i * starGap + starFall;
}

/// Smooth evening sky with a soft glow behind the prize. No lines.
class VictoryBackground extends StatelessWidget {
  const VictoryBackground({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF4A3FC9), Color(0xFF5B6FF5), Color(0xFF3541B8)],
        stops: [0, 0.55, 1],
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.1),
          radius: 0.95,
          colors: [Color(0x59C9B8FF), Color(0x00C9B8FF)],
        ),
      ),
      child: SizedBox.expand(),
    ),
  );
}

/// Three stars that slam into their slots, each with a shock ring and sparks.
class StarsPainter extends CustomPainter {
  final int stars;
  final Animation<double> show;

  StarsPainter({required this.stars, required this.show})
    : super(repaint: show);

  @override
  void paint(Canvas canvas, Size size) {
    final ms = show.value * VictoryTimes.total;
    final big = size.height * 0.94;
    // Every slot first, so a falling star never slips behind one.
    for (final earned in [false, true]) {
      for (var i = 0; i < 3; i++) {
        if (earned && i >= stars) continue;
        final middle = i == 1;
        final width = middle ? big : big * 0.76;
        canvas.save();
        canvas.translate(
          size.width / 2 + (i - 1) * big * 0.92,
          size.height * (middle ? 0.48 : 0.60),
        );
        canvas.rotate((i - 1) * 0.2);
        if (earned) {
          _paintEarned(canvas, i, width, ms);
        } else {
          paintStar3D(canvas, width, earned: false);
        }
        canvas.restore();
      }
    }
  }

  void _paintEarned(Canvas canvas, int i, double width, double ms) {
    final land = VictoryTimes.starLands(i);
    final fall = phase(ms, land - VictoryTimes.starFall, land);
    if (fall == 0) return;
    final after = phase(ms, land, land + 560);
    if (after > 0 && after < 1) {
      final spread = Curves.easeOutCubic.transform(after);
      canvas.drawCircle(
        Offset.zero,
        width * (0.35 + 0.55 * spread),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 0.09 * (1 - after)
          ..color = const Color(
            0xFFFFF0A0,
          ).withValues(alpha: 0.8 * (1 - after)),
      );
      for (var s = 0; s < 10; s++) {
        final a = s * math.pi / 5 + 0.3;
        final d = width * (0.4 + (s.isEven ? 0.75 : 0.52) * spread);
        canvas.drawCircle(
          Offset(
            math.cos(a) * d,
            math.sin(a) * d + width * 0.2 * after * after,
          ),
          width * (s.isEven ? 0.055 : 0.038) * (1 - after),
          Paint()
            ..color = const [
              Color(0xFFFFD866),
              Color(0xFFFF8A9A),
              Color(0xFF6FF0DC),
              Colors.white,
            ][s % 4],
        );
      }
    }
    // Falls towards the screen, then wobbles once on impact.
    final wobble =
        math.sin(after * math.pi * 3) * 0.13 * (1 - after) * (1 - after);
    final scale = 1 + 1.9 * (1 - Curves.easeInCubic.transform(fall)) + wobble;
    canvas.save();
    canvas.scale(scale);
    canvas.rotate((1 - fall) * -0.7);
    if (fall < 0.35) {
      canvas.saveLayer(
        Rect.fromCircle(center: Offset.zero, radius: width),
        Paint()..color = Colors.white.withValues(alpha: fall / 0.35),
      );
      paintStar3D(canvas, width, earned: true);
      canvas.restore();
    } else {
      paintStar3D(canvas, width, earned: true);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(StarsPainter old) => old.stars != stars;
}

/// The prize: drops in, shakes, springs open and glitters. [hop] replays a
/// jump when the coins are doubled.
class ChestPainter extends CustomPainter {
  final Animation<double> show;
  final Animation<double> hop;
  final Animation<double> glitter;

  ChestPainter({required this.show, required this.hop, required this.glitter})
    : super(repaint: Listenable.merge([show, hop, glitter]));

  static const _dark = Color(0xFF4A1F9E);
  static const _gold = [Color(0xFFFFE27A), Color(0xFFF2A01E)];
  static const _goldLip = Color(0xFFA85A00);

  @override
  void paint(Canvas canvas, Size size) {
    final ms = show.value * VictoryTimes.total;
    final drop = phase(ms, VictoryTimes.chestDrop, VictoryTimes.chestLand);
    if (drop == 0) return;
    final w = math.min(size.width, size.height * 1.12);
    final ground = size.height * 0.97;
    final landed = phase(
      ms,
      VictoryTimes.chestLand,
      VictoryTimes.chestLand + 260,
    );
    final shake = phase(
      ms,
      VictoryTimes.chestLand + 130,
      VictoryTimes.chestOpen,
    );
    final open = phase(ms, VictoryTimes.chestOpen, VictoryTimes.chestWide);
    final jump = math.sin(math.pi * hop.value);

    // Flattens on landing and again as it bursts open or hops.
    final squash =
        math.sin(landed * math.pi) * 0.14 +
        math.sin(
              phase(ms, VictoryTimes.chestOpen - 90, VictoryTimes.chestWide) *
                  math.pi *
                  2,
            ) *
            0.09;

    // Shadow stays on the ground.
    final air = (1 - drop) + jump * 0.3;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, ground),
        width: w * 0.92 * (1 - 0.4 * air),
        height: w * 0.11,
      ),
      Paint()..color = const Color(0x4D151A5E),
    );

    if (open > 0) {
      // Round, soft glow; no beams.
      final center = Offset(size.width / 2, ground - w * 0.5);
      final reach = w * 0.95 * Curves.easeOut.transform(open);
      canvas.drawCircle(
        center,
        reach,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xB3FFE27A), Color(0x40FFC93A), Color(0x00FFC93A)],
            stops: [0, 0.45, 1],
          ).createShader(Rect.fromCircle(center: center, radius: reach)),
      );
    }

    canvas.save();
    canvas.translate(
      size.width / 2,
      ground -
          size.height * 1.5 * (1 - Curves.easeInQuad.transform(drop)) -
          jump * w * 0.16,
    );
    if (shake > 0 && shake < 1) {
      canvas.rotate(math.sin(shake * math.pi * 7) * 0.055 * shake);
    }
    canvas.scale(1 + squash, 1 - squash);
    _paintChest(canvas, w, Curves.easeOutBack.transform(open));
    canvas.restore();

    if (open == 1) _paintGlitter(canvas, size, w, ground);
  }

  Paint _fill(Rect rect, List<Color> colors) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
    ).createShader(rect);

  /// Bottom centre of the chest is the origin.
  void _paintChest(Canvas canvas, double w, double open) {
    final half = w * 0.40;
    final bodyTop = -w * 0.37;
    final body = Rect.fromLTRB(-half, bodyTop, half, 0);
    final round = Radius.circular(w * 0.06);

    if (open > 0.5) {
      // The lid has swung back: its inside shows behind the coins.
      final up = (open - 0.5) * 2;
      final back = RRect.fromRectAndCorners(
        Rect.fromLTRB(
          -half * 0.95,
          bodyTop - w * 0.27 * up,
          half * 0.95,
          bodyTop + w * 0.04,
        ),
        topLeft: Radius.circular(w * 0.15),
        topRight: Radius.circular(w * 0.15),
      );
      canvas.drawRRect(back.inflate(w * 0.035), Paint()..color = _goldLip);
      canvas.drawRRect(back.inflate(w * 0.025), _fill(back.outerRect, _gold));
      canvas.drawRRect(
        back,
        _fill(back.outerRect, const [Color(0xFF2C1170), Color(0xFF6A35C9)]),
      );
      // A heap of coins, back row first.
      final coin = w * 0.19;
      for (final (x, y, angle) in const [
        (-0.13, -0.075, 0.6),
        (0.13, -0.08, -0.5),
        (0.0, -0.115, 0.15),
        (-0.27, -0.025, -0.4),
        (0.27, -0.03, 0.5),
        (-0.09, -0.02, 0.3),
        (0.10, -0.015, -0.25),
      ]) {
        paintCoin3D(canvas, Offset(x * w, bodyTop + y * w * up), coin, angle);
      }
    }

    // Body.
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, round),
      Paint()..color = _dark,
    );
    final front = Rect.fromLTRB(-half, bodyTop, half, -w * 0.035);
    canvas.drawRRect(
      RRect.fromRectAndRadius(front, round),
      _fill(front, const [Color(0xFFA274FF), Color(0xFF7443DE)]),
    );
    // Planks.
    final plank = Paint()
      ..color = const Color(0x334A1F9E)
      ..strokeWidth = w * 0.012;
    canvas.drawLine(
      Offset(-half, bodyTop * 0.42),
      Offset(half, bodyTop * 0.42),
      plank,
    );

    void strap(double x, double top, double bottom) {
      final rect = Rect.fromCenter(
        center: Offset(x, (top + bottom) / 2),
        width: w * 0.085,
        height: bottom - top,
      );
      canvas.drawRect(rect, _fill(rect, _gold));
      canvas.drawRect(
        Rect.fromLTRB(rect.right - w * 0.018, top, rect.right, bottom),
        Paint()..color = const Color(0x66A85A00),
      );
    }

    strap(-half * 0.68, bodyTop, -w * 0.035);
    strap(half * 0.68, bodyTop, -w * 0.035);

    // Golden rim along the opening.
    final rim = Rect.fromLTRB(
      -half * 1.05,
      bodyTop - w * 0.01,
      half * 1.05,
      bodyTop + w * 0.065,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rim.translate(0, w * 0.018),
        Radius.circular(w * 0.03),
      ),
      Paint()..color = _goldLip,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rim, Radius.circular(w * 0.03)),
      _fill(rim, _gold),
    );

    if (open <= 0.5) {
      // Closed lid, seen flatter and flatter as it swings back.
      final height = w * 0.27 * (1 - open * 2).clamp(0.0, 1.2);
      final lid = Rect.fromLTRB(
        -half * 1.02,
        bodyTop - height,
        half * 1.02,
        bodyTop + w * 0.005,
      );
      final bow = Radius.elliptical(w * 0.16, height * 0.75);
      canvas.drawRRect(
        RRect.fromRectAndCorners(lid, topLeft: bow, topRight: bow),
        _fill(lid, const [Color(0xFFC3A1FF), Color(0xFF8A57EE)]),
      );
      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndCorners(lid, topLeft: bow, topRight: bow),
      );
      strap(-half * 0.68, lid.top, lid.bottom);
      strap(half * 0.68, lid.top, lid.bottom);
      canvas.restore();
    }

    // Lock with a star keyhole.
    final lock = Rect.fromCenter(
      center: Offset(0, bodyTop + w * 0.075),
      width: w * 0.17,
      height: w * 0.19,
    );
    final lockRound = Radius.circular(w * 0.045);
    canvas.drawRRect(
      RRect.fromRectAndRadius(lock.translate(0, w * 0.02), lockRound),
      Paint()..color = _goldLip,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(lock, lockRound),
      _fill(lock, _gold),
    );
    canvas.save();
    canvas.translate(lock.center.dx, lock.center.dy + w * 0.005);
    canvas.drawPath(starPath(w * 0.05), Paint()..color = _goldLip);
    canvas.restore();
  }

  /// Small four-pointed twinkles that come and go around the coins.
  void _paintGlitter(Canvas canvas, Size size, double w, double ground) {
    const spots = [
      (-0.42, 0.62, 0.0, 0.050),
      (0.40, 0.74, 0.22, 0.060),
      (-0.20, 0.86, 0.45, 0.045),
      (0.18, 0.60, 0.62, 0.040),
      (0.52, 0.46, 0.80, 0.045),
      (-0.54, 0.40, 0.33, 0.040),
    ];
    for (final (x, y, delay, radius) in spots) {
      final t = (glitter.value + delay) % 1;
      final shine = t < 0.4 ? math.sin(t / 0.4 * math.pi) : 0.0;
      if (shine <= 0) continue;
      final r = w * radius * shine;
      canvas.save();
      canvas.translate(size.width / 2 + x * w, ground - y * w);
      canvas.rotate(t * 1.2);
      final twinkle = Path()..moveTo(0, -r);
      for (var i = 1; i <= 4; i++) {
        final a = -math.pi / 2 + i * math.pi / 2;
        twinkle.quadraticBezierTo(0, 0, math.cos(a) * r, math.sin(a) * r);
      }
      canvas.drawPath(twinkle, Paint()..color = const Color(0xFFFFF6CF));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ChestPainter old) => false;
}
