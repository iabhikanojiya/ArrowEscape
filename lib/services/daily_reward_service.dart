import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'economy/economy_service.dart';

class DailyRewardStatus {
  /// Whether today's reward is still waiting.
  final bool canClaim;

  /// 1-7: the day waiting to be claimed, or the one claimed today.
  final int day;

  const DailyRewardStatus({required this.canClaim, required this.day});

  int get coins => DailyRewardService.rewards[day - 1];

  /// Days already ticked off in this week's run.
  int get claimedDays => canClaim ? day - 1 : day;

  /// What tomorrow pays if the run continues.
  int get nextCoins => DailyRewardService.rewards[day % 7];
}

/// One coin reward per calendar day. Consecutive days pay more, up to day 7,
/// then the run starts over; missing a day also starts it over.
///
/// "Reset progress" leaves this alone, so it can't be used to claim twice.
class DailyRewardService {
  DailyRewardService._();
  static final DailyRewardService instance = DailyRewardService._();

  static const List<int> rewards = [5, 6, 8, 10, 12, 15, 25];

  static const _keyLastDay = 'daily_reward_last_day';
  static const _keyRunDay = 'daily_reward_run_day';

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  bool _claiming = false;

  /// Local calendar day as a running number (unaffected by clock changes).
  static int _today() {
    final now = clock();
    return DateTime.utc(now.year, now.month, now.day)
            .millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  Future<DailyRewardStatus> load() async =>
      _statusOf(await SharedPreferences.getInstance());

  DailyRewardStatus _statusOf(SharedPreferences prefs) {
    final last = prefs.getInt(_keyLastDay);
    final run = (prefs.getInt(_keyRunDay) ?? 1).clamp(1, 7);
    if (last == null) return const DailyRewardStatus(canClaim: true, day: 1);
    final days = _today() - last;
    // -1: flew west across midnight. Further back means the phone's date was
    // wrong before, which must not lock the player out.
    if (days == 0 || days == -1) {
      return DailyRewardStatus(canClaim: false, day: run);
    }
    return DailyRewardStatus(canClaim: true, day: days == 1 ? run % 7 + 1 : 1);
  }

  /// Pays today's reward and returns the coins, or null if there is none.
  Future<int?> claim() async {
    if (_claiming) return null;
    _claiming = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final status = _statusOf(prefs);
      if (!status.canClaim) return null;
      // Saved first: closing the app midway can't pay twice.
      await prefs.setInt(_keyRunDay, status.day);
      await prefs.setInt(_keyLastDay, _today());
      await EconomyProvider.instance.addCoins(status.coins);
      return status.coins;
    } finally {
      _claiming = false;
    }
  }
}
