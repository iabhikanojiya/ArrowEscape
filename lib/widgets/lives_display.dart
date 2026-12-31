import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class LivesDisplay extends StatelessWidget {
  final int lives;
  final int maxLives;

  const LivesDisplay({super.key, required this.lives, this.maxLives = 3});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2263),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(maxLives, (index) {
          final filled = index < lives;
          return Padding(
            padding: EdgeInsets.only(left: index == 0 ? 0 : 3),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Icon(
                key: ValueKey(filled),
                filled ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 19,
                color: filled ? AppTheme.heartRed : const Color(0xFF7683C9),
              ),
            ),
          );
        }),
      ),
    );
  }
}
