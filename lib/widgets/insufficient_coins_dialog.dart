import 'package:flutter/material.dart';

import 'chunky_button.dart';
import 'coin_3d.dart';
import 'game_ui.dart';

class InsufficientCoinsDialog extends StatelessWidget {
  final VoidCallback onWatchAd;
  final VoidCallback onCancel;

  const InsufficientCoinsDialog({
    super.key,
    required this.onWatchAd,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return GameDialog(
      picture: const Coin3D(size: 84),
      title: 'Not Enough Coins',
      message: 'You need 10 coins to use a hint.',
      primary: ChunkyTextButton(
        label: 'Watch Ad for Hint',
        icon: Icons.smart_display_rounded,
        onWhite: true,
        onTap: onWatchAd,
      ),
      secondary: ChunkyTextButton(
        label: 'Cancel',
        colors: ChunkyColors.indigo,
        height: 56,
        fontSize: 17,
        onWhite: true,
        onTap: onCancel,
      ),
    );
  }
}
