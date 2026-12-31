import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme/app_theme.dart';
import 'chunky_button.dart';
import 'circle_button.dart';

/// Shared pieces that give every screen the same raised, colourful look.

/// Page colour of the calmer screens (levels, settings, How to Play).
const Color gamePageColor = Color(0xFFE4E8FC);

const Color _cardEdge = Color(0xFFBFC8F2);

/// Back button, big title and an optional widget on the right.
class GameHeader extends StatelessWidget {
  final String title;
  final Color titleColor;
  final Widget? trailing;

  const GameHeader({
    super.key,
    required this.title,
    this.titleColor = AppTheme.ink,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child:
          Row(
                children: [
                  CircleButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    onTap: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: FittedBox(
                          key: ValueKey(title),
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 24,
                              fontFamily: AppTheme.displayFont,
                              fontWeight: FontWeight.w400,
                              color: titleColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  trailing ?? const SizedBox(width: 48),
                ],
              )
              .animate()
              .fadeIn(duration: 300.ms)
              .slideY(begin: -0.3, end: 0, curve: Curves.easeOut),
    );
  }
}

/// White card standing on a solid edge.
class ChunkyCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const ChunkyCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [BoxShadow(color: _cardEdge, offset: Offset(0, 5))],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Small raised square with a white icon.
class ChunkyIcon extends StatelessWidget {
  final IconData icon;
  final ChunkyColors colors;
  final double size;

  const ChunkyIcon({
    super.key,
    required this.icon,
    required this.colors,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size - 3,
      margin: const EdgeInsets.only(bottom: 3),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.top, colors.bottom],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [BoxShadow(color: colors.lip, offset: const Offset(0, 3))],
      ),
      child: Icon(icon, size: size * 0.55, color: Colors.white),
    );
  }
}

/// Raised button with a label and optional pictures around it.
class ChunkyTextButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Widget? trailing;
  final ChunkyColors colors;
  final double height;
  final double fontSize;
  final bool onWhite;

  /// Read aloud instead of [label], for buttons whose pictures say more.
  final String? semanticLabel;
  final VoidCallback? onTap;

  const ChunkyTextButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.trailing,
    this.colors = ChunkyColors.gold,
    this.height = 64,
    this.fontSize = 19,
    this.onWhite = false,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final color = colors.onFace;
    return SizedBox(
      height: height,
      child: ChunkyButton(
        colors: colors,
        radius: height * 0.34,
        rim: onWhite ? gamePageColor : Colors.white,
        label: semanticLabel ?? label,
        onTap: onTap,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: fontSize * 1.25, color: color),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w400,
                      fontSize: fontSize,
                      color: color,
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 7),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Popup shared by the whole game: a picture that sticks out of the top, a
/// title, a message and one or two raised buttons.
class GameDialog extends StatelessWidget {
  final Widget picture;
  final double pictureSize;
  final String title;
  final String message;

  /// Extra line in dark text below the message.
  final String? note;
  final Widget primary;
  final Widget? secondary;

  const GameDialog({
    super.key,
    required this.picture,
    this.pictureSize = 84,
    required this.title,
    required this.message,
    this.note,
    required this.primary,
    this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final overlap = pictureSize * 0.45;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: SingleChildScrollView(
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: EdgeInsets.only(top: overlap),
                child: ChunkyCard(
                  radius: 30,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    pictureSize - overlap + 14,
                    20,
                    20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 25,
                          fontFamily: AppTheme.displayFont,
                          fontWeight: FontWeight.w400,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.subtleText,
                        ),
                      ),
                      if (note != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          note!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      primary,
                      if (secondary != null) ...[
                        const SizedBox(height: 8),
                        secondary!,
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox.square(dimension: pictureSize, child: picture),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round raised badge used as a popup's picture.
class ChunkyBadge extends StatelessWidget {
  final IconData icon;
  final ChunkyColors colors;

  const ChunkyBadge({super.key, required this.icon, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.lip,
        border: Border.all(color: Colors.white, width: 5),
        boxShadow: const [BoxShadow(color: _cardEdge, offset: Offset(0, 4))],
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colors.top, colors.bottom],
          ),
        ),
        child: Center(child: Icon(icon, size: 42, color: Colors.white)),
      ),
    );
  }
}
