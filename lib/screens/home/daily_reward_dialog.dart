import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../services/daily_reward_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../widgets/chunky_button.dart';
import '../../widgets/coin_3d.dart';
import '../../widgets/coin_flight.dart';

/// The week's rewards, with a button to collect today's.
class DailyRewardDialog extends StatefulWidget {
  final DailyRewardStatus status;

  const DailyRewardDialog({super.key, required this.status});

  @override
  State<DailyRewardDialog> createState() => _DailyRewardDialogState();
}

class _DailyRewardDialogState extends State<DailyRewardDialog> {
  late DailyRewardStatus _status = widget.status;
  final GlobalKey _todayKey = GlobalKey();
  bool _busy = false;
  bool _justClaimed = false;

  Future<void> _claim() async {
    if (_busy) return;
    setState(() => _busy = true);
    final from = CoinFlight.centerOf(_todayKey.currentContext);
    int? coins;
    DailyRewardStatus? status;
    try {
      coins = await DailyRewardService.instance.claim();
      if (coins != null && mounted) {
        CoinFlight.fly(context, coins: coins, from: from);
      }
      status = await DailyRewardService.instance.load();
    } catch (e) {
      debugPrint('[DailyReward] claim failed: $e');
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = status ?? _status;
      _justClaimed = coins != null;
    });
    if (coins == null) return;
    HapticService.success();
  }

  @override
  Widget build(BuildContext context) {
    final canClaim = _status.canClaim;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 360),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Daily Reward',
                style: TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontWeight: FontWeight.w400,
                  fontSize: 26,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                canClaim
                    ? 'Come back every day for bigger rewards.'
                    : 'Come back tomorrow for ${_status.nextCoins} coins.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.subtleText,
                ),
              ),
              const SizedBox(height: 16),
              _row(const [1, 2, 3, 4]),
              const SizedBox(height: 8),
              _row(const [5, 6, 7]),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 66,
                child: ChunkyButton(
                  colors: canClaim ? ChunkyColors.gold : ChunkyColors.indigo,
                  radius: 22,
                  rim: const Color(0xFFE4E8FC),
                  label: canClaim ? 'Claim ${_status.coins} coins' : 'Done',
                  onTap: _busy
                      ? null
                      : canClaim
                      ? _claim
                      : () => Navigator.pop(context),
                  child: Center(
                    child: Text(
                      canClaim ? 'Claim ${_status.coins} coins' : 'Done',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFont,
                        fontWeight: FontWeight.w400,
                        fontSize: 20,
                        color: canClaim ? AppTheme.ink : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(List<int> days) => Row(
    children: [
      for (final day in days) ...[
        if (day != days.first) const SizedBox(width: 8),
        Expanded(flex: day == 7 ? 2 : 1, child: _day(day)),
      ],
    ],
  );

  Widget _day(int day) {
    final claimed = day <= _status.claimedDays;
    final today = _status.canClaim && day == _status.day;
    final Color ink = today
        ? AppTheme.ink
        : claimed
        ? Colors.white
        : AppTheme.subtleText;
    final size = day == 7 ? 38.0 : 30.0;
    Widget icon = claimed
        ? Icon(Icons.check_circle_rounded, size: size, color: Colors.white)
        : Coin3D(size: size);
    if (_justClaimed &&
        day == _status.day &&
        !MediaQuery.disableAnimationsOf(context)) {
      icon = icon.animate().scaleXY(
        begin: 0,
        end: 1,
        duration: 520.ms,
        curve: Curves.elasticOut,
      );
    }
    return Semantics(
      label:
          'Day $day, ${DailyRewardService.rewards[day - 1]} coins'
          '${claimed
              ? ', claimed'
              : today
              ? ', ready'
              : ''}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        key: day == _status.day ? _todayKey : null,
        height: 86,
        decoration: BoxDecoration(
          color: claimed
              ? AppTheme.accent
              : today
              ? const Color(0xFFFFC043)
              : AppTheme.chipFill,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: today ? const Color(0xFFE08A00) : Colors.transparent,
            width: 2.5,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(
                today ? 'Today' : 'Day $day',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
              const SizedBox(height: 3),
              icon,
              const SizedBox(height: 2),
              Text(
                '+${DailyRewardService.rewards[day - 1]}',
                style: TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontWeight: FontWeight.w400,
                  fontSize: 16,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
