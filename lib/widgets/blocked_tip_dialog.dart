import 'package:flutter/material.dart';

import '../screens/how_to_play/how_to_play_screen.dart' show HowToPlayDemo;
import 'game_ui.dart';

/// Shown once per install, the first time the player taps an arrow that
/// can't escape. Explains the rule.
class BlockedTipDialog extends StatelessWidget {
  const BlockedTipDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return GameDialog(
      pictureSize: 116,
      picture: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: gamePageColor, width: 5),
        ),
        child: const HowToPlayDemo(variant: HowToPlayDemo.blocked),
      ),
      title: 'Blocked!',
      message:
          'An arrow escapes when the path in front of its arrowhead is '
          'clear. Another arrow is in front of this one, so it can\'t '
          'move yet. A blocked tap costs a heart.',
      note: 'Free the arrow in front first.',
      primary: ChunkyTextButton(
        label: 'Got it',
        onWhite: true,
        onTap: () => Navigator.pop(context),
      ),
    );
  }
}
