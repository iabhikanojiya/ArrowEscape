import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme/app_theme.dart';
import '../services/economy/economy_service.dart';
import 'coin_3d.dart';
import 'coin_flight.dart';

/// The coin counter. Earned coins fly here (see [CoinFlight]) and it hops as
/// each one lands.
class CoinChip extends StatefulWidget {
  static const double coinSize = 32;
  static const double _height = 36;

  /// Whether coins fly to this one. False for the copy shown over popups.
  final bool isTarget;

  const CoinChip({super.key, this.isTarget = true});

  /// Middle of the coin picture in a counter covering [rect].
  static Offset coinCenter(Rect rect) =>
      Offset(rect.left + coinSize / 2 + 2, rect.center.dy);

  @override
  State<CoinChip> createState() => CoinChipState();
}

class CoinChipState extends State<CoinChip> {
  @override
  void initState() {
    super.initState();
    if (widget.isTarget) CoinFlight.attach(this);
  }

  @override
  void dispose() {
    CoinFlight.detach(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final economy = EconomyProvider.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([
        economy.coinsListenable,
        CoinFlight.inFlight,
      ]),
      builder: (context, _) {
        final coins = math.max(
          0,
          economy.coinsListenable.value - CoinFlight.inFlight.value,
        );
        final chip = Container(
          height: CoinChip._height,
          padding: const EdgeInsets.fromLTRB(2, 0, 14, 0),
          decoration: BoxDecoration(
            color: const Color(0xFF1B2263),
            borderRadius: BorderRadius.circular(CoinChip._height / 2),
            border: Border.all(color: const Color(0xFFFFC94D), width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Coin3D(size: CoinChip.coinSize - 4),
              const SizedBox(width: 6),
              Text(
                '$coins',
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontWeight: FontWeight.w400,
                  fontSize: 16,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
        return Semantics(
          label: '$coins coins',
          excludeSemantics: true,
          child: MediaQuery.disableAnimationsOf(context)
              ? chip
              : chip
                    .animate(key: ValueKey(coins))
                    .scaleXY(
                      begin: 1.14,
                      end: 1,
                      curve: Curves.easeOut,
                      duration: 220.ms,
                    ),
        );
      },
    );
  }
}
