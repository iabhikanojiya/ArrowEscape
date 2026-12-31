import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../game/levels/level_world.dart';
import '../../widgets/app_motion.dart';

enum LevelTileState { completed, current, open, locked }

/// Chunky, raised level button.
class LevelTile extends StatelessWidget {
  /// Tile height as a share of its width.
  static const double aspect = 1.0;

  final int levelId;
  final LevelTileState state;

  final double width;
  final VoidCallback? onTap;

  const LevelTile({
    super.key,
    required this.levelId,
    required this.state,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final locked = state == LevelTileState.locked;
    final face = _faces[state]!;
    final shape = LevelWorlds.shapeFor(levelId);
    final label = locked
        ? 'Level $levelId, locked'
        : state == LevelTileState.completed
        ? 'Level $levelId, $shape, completed'
        : 'Level $levelId, $shape';

    Widget tile = SizedBox(
      width: width,
      height: width * aspect,
      child: CustomPaint(
        painter: _TilePainter(face),
        child: Stack(
          children: [
            Positioned(
              left: width * 0.13,
              right: width * 0.13,
              top: width * 0.12,
              height: width * 0.66,
              child: Center(
                child: locked
                    ? Icon(
                        Icons.lock_rounded,
                        size: width * 0.40,
                        color: Colors.white,
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$levelId',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFont,
                            fontWeight: FontWeight.w400,
                            fontSize: width * 0.42,
                            height: 1.1,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                color: face.lip,
                                offset: Offset(0, width * 0.028),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );

    // Draws the eye to the next level, then rests.
    if (state == LevelTileState.current &&
        !MediaQuery.disableAnimationsOf(context)) {
      tile = tile
          .animate(onPlay: (c) => c.repeat(reverse: true, count: 10))
          .scaleXY(
            begin: 1,
            end: 1.06,
            duration: 700.ms,
            curve: Curves.easeInOut,
          );
    }

    return Semantics(
      button: true,
      enabled: !locked,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: PressScale(
        enabled: !locked,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: tile,
        ),
      ),
    );
  }

  static const _faces = {
    LevelTileState.completed: _Face(
      top: Color(0xFF7F90FF),
      bottom: AppTheme.accent,
      lip: Color(0xFF3A49C2),
    ),
    LevelTileState.current: _Face(
      top: Color(0xFFFFD25E),
      bottom: Color(0xFFF7A928),
      lip: Color(0xFFC77700),
    ),
    LevelTileState.open: _Face(
      top: Color(0xFFA08CFF),
      bottom: Color(0xFF8267EE),
      lip: Color(0xFF5B41C4),
    ),
    LevelTileState.locked: _Face(
      top: Color(0xFFB6BEDF),
      bottom: Color(0xFF99A3CC),
      lip: Color(0xFF7681B0),
    ),
  };
}

class _Face {
  final Color top;
  final Color bottom;
  final Color lip;

  const _Face({required this.top, required this.bottom, required this.lip});
}

/// White rim and a raised, glossy face. No blurs, so long lists
/// scroll smoothly.
class _TilePainter extends CustomPainter {
  final _Face face;

  const _TilePainter(this.face);

  static const _edge = Color(0xFFB9C2EE);

  static Path _squircle(Rect rect) => ContinuousRectangleBorder(
    borderRadius: BorderRadius.circular(rect.width * 0.72),
  ).getOuterPath(rect);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final white = Paint()..color = Colors.white;
    final edge = Paint()..color = _edge;
    final drop = w * 0.035;

    final rim = _squircle(Rect.fromLTWH(0, 0, w, w * 0.95));
    canvas.drawPath(rim.shift(Offset(0, drop * 0.8)), edge);
    canvas.drawPath(rim, white);

    final inset = w * 0.065;
    final base = Rect.fromLTWH(inset, inset, w - inset * 2, w * 0.82);
    canvas.drawPath(_squircle(base), Paint()..color = face.lip);
    final top = Rect.fromLTWH(
      base.left,
      base.top,
      base.width,
      base.height - w * 0.055,
    );
    final topPath = _squircle(top);
    canvas.drawPath(
      topPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [face.top, face.bottom],
        ).createShader(top),
    );
    canvas.save();
    canvas.clipPath(topPath);
    canvas.drawOval(
      Rect.fromLTWH(
        top.left - w * 0.15,
        top.top - w * 0.34,
        w * 1.17,
        w * 0.62,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TilePainter old) => old.face != face;
}
