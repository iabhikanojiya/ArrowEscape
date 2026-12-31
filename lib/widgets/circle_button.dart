import 'package:flutter/material.dart';

import 'chunky_button.dart';

/// Raised icon button for headers and the game's controls.
class CircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;

  const CircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: SizedBox(
        width: size,
        height: size + 2,
        child: ChunkyButton(
          colors: ChunkyColors.indigo,
          radius: size * 0.34,
          label: tooltip,
          onTap: onTap,
          child: Icon(icon, size: size * 0.5, color: Colors.white),
        ),
      ),
    );
  }
}
