import 'package:flutter/material.dart';

import 'chunky_button.dart';
import 'game_ui.dart';

/// Shown once a flexible Google Play update has finished downloading.
/// Styled like the app's other dialogs (see AdUnavailableDialog).
class UpdateReadyDialog extends StatelessWidget {
  final VoidCallback onRestart;
  final VoidCallback onLater;

  const UpdateReadyDialog({
    super.key,
    required this.onRestart,
    required this.onLater,
  });

  @override
  Widget build(BuildContext context) {
    return GameDialog(
      picture: const ChunkyBadge(
        icon: Icons.system_update_rounded,
        colors: ChunkyColors.teal,
      ),
      title: 'Update Downloaded',
      message:
          'A new version of Arrow Escape is ready. Restart the app to '
          'finish updating. Your progress is kept.',
      primary: ChunkyTextButton(
        label: 'RESTART',
        onWhite: true,
        onTap: () {
          Navigator.pop(context);
          onRestart();
        },
      ),
      secondary: ChunkyTextButton(
        label: 'LATER',
        colors: ChunkyColors.indigo,
        height: 56,
        fontSize: 17,
        onWhite: true,
        onTap: () {
          Navigator.pop(context);
          onLater();
        },
      ),
    );
  }
}
