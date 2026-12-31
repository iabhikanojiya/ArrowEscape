import 'package:flutter/material.dart';

import 'chunky_button.dart';
import 'game_ui.dart';

class AdUnavailableDialog extends StatelessWidget {
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const AdUnavailableDialog({
    super.key,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  factory AdUnavailableDialog.forLives({required VoidCallback onRestart}) {
    return AdUnavailableDialog(
      title: 'Ad Not Available',
      message: "There's no ad available right now. Please restart the level.",
      primaryLabel: 'Restart Level',
      onPrimary: onRestart,
      secondaryLabel: 'Close',
      onSecondary: null,
    );
  }

  factory AdUnavailableDialog.forHint({
    required VoidCallback onTryAgain,
    required VoidCallback onClose,
  }) {
    return AdUnavailableDialog(
      title: 'Ad Not Available',
      message: 'No ads are available right now. Please try again.',
      primaryLabel: 'Try Again',
      onPrimary: onTryAgain,
      secondaryLabel: 'Close',
      onSecondary: onClose,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameDialog(
      picture: const ChunkyBadge(
        icon: Icons.wifi_off_rounded,
        colors: ChunkyColors.violet,
      ),
      title: title,
      message: message,
      primary: ChunkyTextButton(
        label: primaryLabel,
        onWhite: true,
        onTap: () {
          Navigator.pop(context);
          onPrimary();
        },
      ),
      secondary: secondaryLabel == null
          ? null
          : ChunkyTextButton(
              label: secondaryLabel!,
              colors: ChunkyColors.indigo,
              height: 56,
              fontSize: 17,
              onWhite: true,
              onTap: () {
                Navigator.pop(context);
                onSecondary?.call();
              },
            ),
    );
  }
}
