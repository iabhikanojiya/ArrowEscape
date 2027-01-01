import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../game/levels/level_world.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/game_star.dart';

enum LevelTileState { completed, current, open, locked }

/// Chunky, raised level button with a tray of stars under it.
class LevelTile extends StatelessWidget {
  /// Tile height as a share of its width, including the star tray below
  /// the card.
  static const double aspect = 1.28;

  final int levelId;
  final LevelTileState state;

  /// Best result, 1-3. Tiles that are not completed show empty stars.
  final int stars;

  final double width;
  final VoidCallback? onTap;

  const LevelTile({
    super.key,
    required this.levelId,
    required this.state,
    this.stars = 0,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final locked = state == LevelTileState.locked;
    final showStars = state == LevelTileState.completed && stars > 0;
    final face = _faces[state]!;
    final shape = LevelWorlds.shapeFor(levelId);
    final label = locked
        ? 'Level $levelId, locked'
        : showStars
        ? 'Level $levelId, $shape, completed, $stars of 3 stars'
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
            for (var i = 0; i < 3; i++)
              Positioned(
                left: width * (0.5 + (i - 1) * 0.28 - 0.135),
                top: width * 0.965,
                child: GameStar(
                  size: width * 0.27,
                  earned: showStars && i < stars,
                  onLight: true,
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
      top: Color(0xFF8BE06A),
      bottom: Color(0xFF55BF45),
      lip: Color(0xFF34902F),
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

/// Star tray, white rim and a raised, glossy face. No blurs, so long lists
/// scroll smoothly.
class _TilePainter extends CustomPainter {
  final _Face face;

  const _TilePainter(this.face);

  static const _edge = Color(0xFFB9C2EE);
  static const _tray = Color(0xFFF3F6FF);

  static Path _squircle(Rect rect) => ContinuousRectangleBorder(
    borderRadius: BorderRadius.circular(rect.width * 0.72),
  ).getOuterPath(rect);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final white = Paint()..color = Colors.white;
    final edge = Paint()..color = _edge;
    final drop = w * 0.035;

    // The card sits on top of the tray.
    final tray = RRect.fromLTRBR(
      w * 0.01,
      w * 0.78,
      w * 0.99,
      w * 1.24,
      Radius.circular(w * 0.15),
    );
    canvas.drawRRect(tray.shift(Offset(0, drop)), edge);
    canvas.drawRRect(tray, Paint()..color = _tray);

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
