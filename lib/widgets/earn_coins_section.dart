import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'coin_3d.dart';
import 'game_ui.dart';

class EarnCoinsSection extends StatelessWidget {
  final VoidCallback onWatchAd;

  const EarnCoinsSection({super.key, required this.onWatchAd});

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Coin3D(size: 46),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Earn 3 coins',
                  style: TextStyle(
                    fontSize: 17,
                    fontFamily: AppTheme.displayFont,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.ink,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Watch a short ad to earn 3 coins.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.subtleText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 116,
            child: ChunkyTextButton(
              label: 'Watch Ad',
              icon: Icons.smart_display_rounded,
              height: 54,
              fontSize: 15,
              onWhite: true,
              onTap: onWatchAd,
            ),
          ),
        ],
      ),
    );
  }
}
