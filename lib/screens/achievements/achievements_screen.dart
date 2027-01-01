import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/achievements/achievement_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../widgets/coin_flight.dart';
import '../../widgets/economy_chips.dart';
import '../../widgets/game_background.dart';
import '../../widgets/game_ui.dart';
import 'achievements_view.dart';

/// Trophy room: overall progress and the rewards waiting to be claimed.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  /// Null until first loaded.
  List<AchievementStatus>? _achievements;
  final Set<String> _claiming = {};

  @override
  void initState() {
    super.initState();
    _load().then((achievements) {
      if (mounted) setState(() => _achievements = achievements);
    });
  }

  Future<List<AchievementStatus>> _load() async {
    try {
      return await AchievementService.instance.load();
    } catch (e) {
      debugPrint('[Achievements] load failed: $e');
      return _achievements ?? const [];
    }
  }

  Future<void> _claim(AchievementStatus achievement, Offset? from) async {
    final id = achievement.def.id;
    if (_claiming.contains(id)) return;
    setState(() => _claiming.add(id));
    int? awarded;
    try {
      awarded = await AchievementService.instance.claim(id);
      if (awarded != null && mounted) {
        CoinFlight.fly(context, coins: awarded, from: from);
      }
    } catch (e) {
      debugPrint('[Achievements] claim failed: $e');
    }
    final achievements = await _load();
    if (!mounted) return;
    setState(() {
      _claiming.remove(id);
      _achievements = achievements;
    });
    if (awarded == null) return;
    HapticService.success();
    AchievementToast.show(
      context,
      title: achievement.def.title,
      coins: awarded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final achievements = _achievements;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF6C7FF8),
        body: Stack(
          children: [
            const Positioned.fill(child: GameBackground(glow: 0.3)),
            SafeArea(
              child: Column(
                children: [
                  const GameHeader(
                    title: 'Achievements',
                    titleColor: Colors.white,
                    trailing: CoinChip(),
                  ),
                  Expanded(
                    child: achievements == null
                        ? const Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: AchievementsView(
                                achievements: achievements,
                                claimingIds: _claiming,
                                onClaim: _claim,
                              ),
                            ),
                          ),
                  ),
                  const BannerAdWidget(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
