import 'package:flutter/material.dart';

import 'app_motion.dart';

class ChunkyColors {
  final Color top;
  final Color bottom;
  final Color lip;

  const ChunkyColors(this.top, this.bottom, this.lip);

  /// Readable text and icon colour on this button.
  Color get onFace =>
      identical(this, gold) ? const Color(0xFF111735) : Colors.white;

  static const gold = ChunkyColors(
    Color(0xFFFFD866),
    Color(0xFFF9A826),
    Color(0xFFC26F00),
  );
  static const indigo = ChunkyColors(
    Color(0xFF7F90FF),
    Color(0xFF4F62EC),
    Color(0xFF2F3DAE),
  );
  static const violet = ChunkyColors(
    Color(0xFFB08BFF),
    Color(0xFF8257EE),
    Color(0xFF5733B8),
  );
  static const teal = ChunkyColors(
    Color(0xFF45D9C4),
    Color(0xFF17AE9B),
    Color(0xFF0B7A6D),
  );
  static const coral = ChunkyColors(
    Color(0xFFFF8A9A),
    Color(0xFFF43F5E),
    Color(0xFFB01E3C),
  );
}

/// Raised, glossy button with a white rim, matching the level tiles.
class ChunkyButton extends StatelessWidget {
  final ChunkyColors colors;
  final double radius;

  /// Give it a tint on white surfaces, where a white rim would vanish.
  final Color rim;
  final String label;
  final VoidCallback? onTap;
  final Widget child;

  const ChunkyButton({
    super.key,
    required this.colors,
    required this.radius,
    this.rim = Colors.white,
    required this.label,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: PressScale(
        enabled: onTap != null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedOpacity(
            opacity: onTap == null ? 0.55 : 1,
            duration: const Duration(milliseconds: 200),
            child: CustomPaint(
              painter: _ChunkyPainter(colors, radius, rim),
              // Keeps content on the raised face.
              child: Padding(
                padding: const EdgeInsets.fromLTRB(7, 6, 7, 13),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChunkyPainter extends CustomPainter {
  final ChunkyColors colors;
  final double radius;
  final Color rim;

  const _ChunkyPainter(this.colors, this.radius, this.rim);

  @override
  void paint(Canvas canvas, Size size) {
    RRect rr(double l, double t, double r, double b, double radius) =>
        RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));
    final w = size.width, h = size.height;
    canvas.drawRRect(
      rr(0, 4, w, h, radius),
      Paint()..color = const Color(0x55202A7A),
    );
    canvas.drawRRect(rr(0, 0, w, h - 4, radius), Paint()..color = rim);
    canvas.drawRRect(
      rr(4, 4, w - 4, h - 8, radius - 4),
      Paint()..color = colors.lip,
    );
    final face = rr(4, 4, w - 4, h - 13, radius - 4);
    canvas.drawRRect(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.top, colors.bottom],
        ).createShader(face.outerRect),
    );
    canvas.save();
    canvas.clipRRect(face);
    canvas.drawOval(
      Rect.fromLTWH(-w * 0.1, -h * 0.35, w * 1.2, h * 0.75),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChunkyPainter old) =>
      old.colors != colors || old.radius != radius || old.rim != rim;
}
