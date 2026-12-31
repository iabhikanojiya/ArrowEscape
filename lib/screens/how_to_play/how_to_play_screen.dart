import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../game/rendering/path_geometry.dart';
import '../../game/rendering/puzzle_painter.dart' show PuzzlePalette;
import '../../models/arrow.dart';
import '../../models/puzzle_path.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../widgets/chunky_button.dart';
import '../../widgets/game_ui.dart';

class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: gamePageColor,
      body: SafeArea(
        child: Column(
          children: [
            const GameHeader(title: 'How to Play'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  const Text(
                    'Every arrow is a track. Set them free.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.subtleText,
                    ),
                  ).animate().fadeIn(duration: 300.ms),
                  const SizedBox(height: 14),
                  _Step(
                    index: 0,
                    title: 'Spot the arrows',
                    description:
                        'Each line with an arrowhead is one arrow. Bent lines are a single arrow too, corners included.',
                    variant: HowToPlayDemo.spot,
                  ),
                  _Step(
                    index: 1,
                    title: 'The arrowhead shows the way',
                    description:
                        'An arrow can only leave in the direction its arrowhead points. Its body follows the arrowhead out, bends and all.',
                    variant: HowToPlayDemo.direction,
                  ),
                  _Step(
                    index: 2,
                    title: 'Tap a free arrow',
                    description:
                        'If the path in front of its arrowhead is clear, the arrow escapes. Arrows beside its body don\'t matter.',
                    variant: HowToPlayDemo.escape,
                  ),
                  _Step(
                    index: 3,
                    title: 'Blocked costs a heart',
                    description:
                        'If another arrow is anywhere in front of the arrowhead, it flashes red, stays put and you lose a heart. Free the one in front first.',
                    variant: HowToPlayDemo.blocked,
                  ),
                  _Step(
                    index: 4,
                    title: 'Clear the board',
                    description:
                        'Free every arrow to win coins and unlock the next level. Each heart you have left earns a star.',
                    variant: HowToPlayDemo.clear,
                  ),
                  const SizedBox(height: 20),
                  ChunkyCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const ChunkyIcon(
                              icon: Icons.lightbulb_rounded,
                              colors: ChunkyColors.gold,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Follow each arrowhead to the edge of the board. Nothing in front? Tap it! Stuck? Use a Hint to highlight a safe move, or Undo to take a step back.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.ink.withValues(alpha: 0.75),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                      .animate(delay: 0.ms)
                      .fadeIn(duration: 350.ms)
                      .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
              child:
                  ChunkyTextButton(
                        label: 'Start playing',
                        onTap: () {
                          HapticService.lightImpact();
                          AudioService.instance.play(GameSound.button);
                          Navigator.pop(context);
                        },
                      )
                      .animate(delay: 480.ms)
                      .fadeIn(duration: 320.ms)
                      .slideY(begin: 0.12, end: 0, curve: Curves.easeOutCubic),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final int index;
  final String title;
  final String description;
  final int variant;

  const _Step({
    required this.index,
    required this.title,
    required this.description,
    required this.variant,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child:
          ChunkyCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: AppTheme.chipFill,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      padding: const EdgeInsets.all(9),
                      child: HowToPlayDemo(variant: variant),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.accent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Step ${index + 1}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              height: 1.15,
                              fontFamily: AppTheme.displayFont,
                              fontWeight: FontWeight.w400,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            description,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
              .animate(delay: (index < 3 ? 90 * index + 60 : 0).ms)
              .fadeIn(duration: 340.ms)
              .slideY(begin: 0.05, end: 0, curve: Curves.easeOutCubic),
    );
  }
}

/// Small illustration of one gameplay rule (used by How to Play and the
/// first-time "blocked" tip).
class HowToPlayDemo extends StatelessWidget {
  static const int spot = 0;
  static const int escape = 1;
  static const int blocked = 2;
  static const int clear = 3;
  static const int direction = 4;

  final int variant;

  const HowToPlayDemo({super.key, required this.variant});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _DemoPainter(variant), size: Size.infinite);
}

class _DemoPainter extends CustomPainter {
  final int variant;

  _DemoPainter(this.variant);

  @override
  void paint(Canvas canvas, Size size) {
    const grid = 5;
    final cell = size.width / grid;
    final stroke = (cell * 0.22).clamp(4.0, 7.0);

    _drawDots(canvas, size, cell, grid);

    switch (variant) {
      case 0:
        _drawStatic(
          canvas,
          cell,
          stroke,
          const [
            GridPoint(0, 1),
            GridPoint(1, 1),
            GridPoint(1, 3),
            GridPoint(3, 3),
          ],
          ArrowDirection.right,
          PuzzlePalette.ink,
        );
        _drawStatic(
          canvas,
          cell,
          stroke,
          const [GridPoint(4, 4), GridPoint(4, 0)],
          ArrowDirection.up,
          PuzzlePalette.ink,
        );
        break;
      case 1:
        // Free: the lane ahead of the arrowhead is clear. The other arrow
        // only sits beside the body, so it doesn't matter.
        _drawStatic(
          canvas,
          cell,
          stroke,
          const [GridPoint(2, 1), GridPoint(4, 1)],
          ArrowDirection.right,
          PuzzlePalette.ink,
        );
        _drawLane(
          canvas,
          Offset(cell * 3.3, cell * 3.5),
          Offset(cell * 5, cell * 3.5),
          stroke,
          PuzzlePalette.accent,
        );
        _drawStatic(
          canvas,
          cell,
          stroke,
          const [GridPoint(0, 1), GridPoint(0, 3), GridPoint(2, 3)],
          ArrowDirection.right,
          PuzzlePalette.accent,
        );
        break;
      case 2:
        // Blocked: another arrow crosses the lane ahead of the arrowhead.
        _drawStatic(
          canvas,
          cell,
          stroke,
          const [GridPoint(4, 0), GridPoint(4, 3)],
          ArrowDirection.down,
          PuzzlePalette.ink,
        );
        _drawLane(
          canvas,
          Offset(cell * 3.4, cell * 2.5),
          Offset(cell * 4.1, cell * 2.5),
          stroke,
          PuzzlePalette.blocked,
        );
        canvas.save();
        canvas.translate(2, 0);
        _drawStatic(
          canvas,
          cell,
          stroke,
          const [GridPoint(0, 4), GridPoint(0, 2), GridPoint(2, 2)],
          ArrowDirection.right,
          PuzzlePalette.blocked,
        );
        canvas.restore();
        break;
      case 4:
        // Bent arrow pointing up: it leaves along the arrowhead's lane only.
        _drawLane(
          canvas,
          Offset(cell * 3.5, cell * 1.7),
          Offset(cell * 3.5, 0),
          stroke,
          PuzzlePalette.accent,
        );
        _drawStatic(
          canvas,
          cell,
          stroke,
          const [
            GridPoint(1, 4),
            GridPoint(1, 3),
            GridPoint(3, 3),
            GridPoint(3, 2),
          ],
          ArrowDirection.up,
          PuzzlePalette.ink,
        );
        break;
      case 3:
        _drawStatic(
          canvas,
          cell,
          stroke,
          const [GridPoint(1, 2), GridPoint(3, 2)],
          ArrowDirection.right,
          PuzzlePalette.ink.withValues(alpha: 0.85),
        );
        final center = Offset(cell * 4, cell * 1);
        final r = cell * 0.42;
        canvas.drawCircle(center, r, Paint()..color = AppTheme.accent);
        final checkPaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke * 0.55
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        final checkPath = Path()
          ..moveTo(center.dx - r * 0.45, center.dy + r * 0.05)
          ..lineTo(center.dx - r * 0.08, center.dy + r * 0.4)
          ..lineTo(center.dx + r * 0.48, center.dy - r * 0.32);
        canvas.drawPath(checkPath, checkPaint);
        break;
    }
  }

  void _drawDots(Canvas canvas, Size size, double cell, int grid) {
    final paint = Paint()
      ..color = PuzzlePalette.dot.withValues(alpha: 0.30)
      ..style = PaintingStyle.fill;
    final r = math.max(0.8, cell * 0.032);
    for (int i = 0; i <= grid; i++) {
      for (int j = 0; j <= grid; j++) {
        canvas.drawCircle(Offset(i * cell, j * cell), r, paint);
      }
    }
  }

  void _drawStatic(
    Canvas canvas,
    double cell,
    double stroke,
    List<GridPoint> points,
    ArrowDirection direction,
    Color color,
  ) {
    final traced = PathGeometry.buildTracedPath(
      PuzzlePath(id: 'demo', points: points, direction: direction),
      cell,
    );
    canvas.drawPath(traced.polyline, _stroke(color, stroke));
    _drawHead(
      canvas,
      traced.vertices[points.length - 1],
      _angle(direction),
      stroke,
      color,
    );
  }

  /// Dashed lane ahead of an arrowhead: the only path that must be clear.
  void _drawLane(
    Canvas canvas,
    Offset from,
    Offset to,
    double stroke,
    Color color,
  ) {
    final paint = _stroke(color.withValues(alpha: 0.5), stroke * 0.5);
    final length = (to - from).distance;
    final step = (to - from) / length;
    for (double d = 0; d < length; d += stroke * 1.7) {
      canvas.drawLine(
        from + step * d,
        from + step * math.min(d + stroke * 0.7, length),
        paint,
      );
    }
  }

  Paint _stroke(Color color, double width) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  }

  double _angle(ArrowDirection direction) {
    switch (direction) {
      case ArrowDirection.up:
        return -math.pi / 2;
      case ArrowDirection.down:
        return math.pi / 2;
      case ArrowDirection.left:
        return math.pi;
      case ArrowDirection.right:
        return 0;
    }
  }

  void _drawHead(
    Canvas canvas,
    Offset position,
    double angle,
    double stroke,
    Color color,
  ) {
    final len = stroke * 2.7;
    final half = stroke * 1.35;
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.rotate(angle);
    final head = Path()
      ..moveTo(len * 0.58, 0)
      ..lineTo(-len * 0.42, -half)
      ..lineTo(-len * 0.42, half)
      ..close();
    canvas.drawPath(head, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DemoPainter oldDelegate) =>
      oldDelegate.variant != variant;
}
