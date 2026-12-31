import 'package:flutter/material.dart';

import 'chunky_button.dart';
import 'game_ui.dart';

class OutOfLivesDialog extends StatelessWidget {
  final VoidCallback onWatchAd;
  final VoidCallback onRestart;

  const OutOfLivesDialog({
    super.key,
    required this.onWatchAd,
    required this.onRestart,
  });

  @override
  Widget build(BuildContext context) {
    return GameDialog(
      picture: const ChunkyBadge(
        icon: Icons.favorite_rounded,
        colors: ChunkyColors.coral,
      ),
      title: 'Out of Lives',
      message:
          'You\'ve used all 3 lives. '
          'Watch a short ad to get 1 extra life.',
      primary: ChunkyTextButton(
        label: 'Watch Ad  +1 Life',
        icon: Icons.smart_display_rounded,
        onWhite: true,
        onTap: onWatchAd,
      ),
      secondary: ChunkyTextButton(
        label: 'Restart Level',
        icon: Icons.refresh_rounded,
        colors: ChunkyColors.indigo,
        height: 56,
        fontSize: 17,
        onWhite: true,
        onTap: onRestart,
      ),
    );
  }
}
