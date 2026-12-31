import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/app_motion.dart';

/// The game's title: letters drop in one by one while a bent arrow, like the
/// ones on the boards, draws itself around them. Then the letters sway.
class HomeLogo extends StatefulWidget {
  static const Size designSize = Size(340, 226);

  const HomeLogo({super.key});

  @override
  State<HomeLogo> createState() => _HomeLogoState();
}

class _HomeLogoState extends State<HomeLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  late final List<_Letter> _letters = [
    ..._line('ARROW', 73, 34, const [
      Color(0xFFFFE27A),
      Color(0xFFF9A826),
    ], const Color(0xFFC26F00)),
    ..._line('ESCAPE', 70, 112, const [
      Colors.white,
      Color(0xFFC9D2FF),
    ], const Color(0xFF7F90FF)),
  ];

  static List<_Letter> _line(
    String text,
    double size,
    double top,
    List<Color> fill,
    Color lip,
  ) {
    // Letters are painted centred on the origin, so the shading is too.
    TextPainter painter(String char, Paint paint) => TextPainter(
      text: TextSpan(
        text: char,
        style: TextStyle(
          fontFamily: AppTheme.displayFont,
          fontSize: size,
          height: 1,
          foreground: paint,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final letters = <_Letter>[];
    var x = 0.0;
    for (final char in text.split('')) {
      final face = painter(
        char,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: fill,
          ).createShader(Rect.fromLTWH(0, size * -0.36, 1, size * 0.72)),
      );
      letters.add(
        _Letter(
          offset: Offset(x, top),
          face: face,
          lip: painter(char, Paint()..color = lip),
          outline: painter(
            char,
            Paint()
              ..color = _outline
              ..style = PaintingStyle.stroke
              ..strokeWidth = 13
              ..strokeJoin = StrokeJoin.round,
          ),
        ),
      );
      x += face.width + 2;
    }
    final shift = (HomeLogo.designSize.width - x + 2) / 2;
    for (final letter in letters) {
      letter.offset += Offset(shift, 0);
    }
    return letters;
  }

  static const _outline = Color(0xFF1B2263);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_intro.value > 0 || _intro.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    for (final letter in _letters) {
      letter.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: 'Arrow Escape',
      child: AmbientLoop(
        period: const Duration(milliseconds: 3600),
        builder: (_, loop) => RepaintBoundary(
          child: CustomPaint(
            size: HomeLogo.designSize,
            painter: _LogoPainter(_letters, _intro, loop),
          ),
        ),
      ),
    );
  }
}

class _Letter {
  Offset offset;
  final TextPainter face;
  final TextPainter lip;
  final TextPainter outline;

  _Letter({
    required this.offset,
    required this.face,
    required this.lip,
    required this.outline,
  });

  void dispose() {
    face.dispose();
    lip.dispose();
    outline.dispose();
  }
}

class _LogoPainter extends CustomPainter {
  final List<_Letter> letters;
  final Animation<double> intro;
  final Animation<double> loop;

  _LogoPainter(this.letters, this.intro, this.loop)
    : super(repaint: Listenable.merge([intro, loop]));

  @override
  void paint(Canvas canvas, Size size) {
    _paintArrow(canvas);
    // Whole-word passes, so no letter's outline covers its neighbour.
    _pass(canvas, (l) => l.outline, 7);
    _pass(canvas, (l) => l.outline, 0);
    _pass(canvas, (l) => l.lip, 4);
    _pass(canvas, (l) => l.face, 0);
  }

  void _pass(Canvas canvas, TextPainter Function(_Letter) layer, double dy) {
    for (var i = 0; i < letters.length; i++) {
      final local = ((intro.value - i * 0.045) / 0.32).clamp(0.0, 1.0);
      if (local == 0) continue;
      final letter = letters[i];
      final pop = Curves.easeOutBack.transform(local);
      final drop = (1 - Curves.easeOutCubic.transform(local)) * -46;
      final sway =
          math.sin(2 * math.pi * (loop.value - i * 0.08)) -
          math.sin(-2 * math.pi * i * 0.08);
      final center =
          letter.offset + Offset(letter.face.width / 2, letter.face.height / 2);
      canvas.save();
      canvas.translate(center.dx, center.dy + drop + sway * 1.8 + dy);
      canvas.scale(pop);
      layer(
        letter,
      ).paint(canvas, Offset(-letter.face.width / 2, -letter.face.height / 2));
      canvas.restore();
    }
  }

  void _paintArrow(Canvas canvas) {
    final t = Curves.easeInOutCubic.transform(
      ((intro.value - 0.3) / 0.7).clamp(0.0, 1.0),
    );
    if (t == 0) return;
    const r = Radius.circular(18);
    final track = Path()
      ..moveTo(20, 92)
      ..lineTo(20, 190)
      ..arcToPoint(const Offset(38, 208), radius: r, clockwise: false)
      ..lineTo(302, 208)
      ..arcToPoint(const Offset(320, 190), radius: r, clockwise: false)
      ..lineTo(320, 44);
    final metric = track.computeMetrics().first;
    final end = metric.length * t;
    final body = metric.extractPath(0, end);
    final tip = metric.getTangentForOffset(end)!;
    // The tip strains forward a little, eager to leave.
    final push = 3 * (1 - math.cos(4 * math.pi * loop.value));

    void draw(Color color, double width, double grow, double dy) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.save();
      canvas.translate(0, dy);
      canvas.drawPath(body, paint);
      canvas.translate(
        tip.position.dx + tip.vector.dx * push,
        tip.position.dy + tip.vector.dy * push,
      );
      canvas.rotate(math.atan2(tip.vector.dy, tip.vector.dx));
      final head = Path()
        ..moveTo(24, 0)
        ..lineTo(-2, -15)
        ..lineTo(-2, 15)
        ..close();
      if (push > 0) {
        canvas.drawLine(Offset(-push, 0), Offset.zero, paint);
      }
      canvas.drawPath(head, paint..strokeWidth = grow);
      canvas.drawPath(head, Paint()..color = color);
      canvas.restore();
    }

    draw(_HomeLogoState._outline, 22, 15, 4);
    draw(_HomeLogoState._outline, 22, 15, 0);
    draw(const Color(0xFFFF6B81), 11, 4, 0);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.letters != letters;
}
