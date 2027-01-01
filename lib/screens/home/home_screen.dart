import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/constants/app_constants.dart';
import '../../core/route_observer.dart';
import '../../core/theme/app_theme.dart';
import '../../repositories/generated_level_repository.dart';
import '../../services/achievements/achievement_service.dart';
import '../../services/audio/audio_service.dart';
import '../../services/daily_reward_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../services/storage/storage_service.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../widgets/chunky_button.dart';
import '../../widgets/economy_chips.dart';
import '../../widgets/game_background.dart';
import 'daily_reward_dialog.dart';
import '../leaderboard/leaderboard_screen.dart';
import 'home_logo.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with RouteAware, WidgetsBindingObserver {
  int _unlockedLevel = 1;
  int _completedLevels = 0;
  final int _totalLevels = AppConstants.maxLevels;
  bool _isLoading = true;
  DailyRewardStatus? _daily;
  bool _dailyOpen = false;

  /// Achievement rewards waiting to be claimed.
  int _claimable = 0;
  final GeneratedLevelRepository _repository = GeneratedLevelRepository();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadProgress();
    _loadDailyReward();
    _loadClaimable();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) appRouteObserver.subscribe(this, route);
  }

  /// The day may have changed while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadDailyReward();
  }

  /// Back on this screen (from a level, the level list, settings...).
  @override
  void didPopNext() {
    _loadProgress();
    _loadDailyReward();
    _loadClaimable();
  }

  Future<void> _loadClaimable() async {
    try {
      final all = await AchievementService.instance.load();
      final count = all
          .where((a) => a.state == AchievementState.claimable)
          .length;
      if (mounted) setState(() => _claimable = count);
    } catch (e) {
      debugPrint('[Achievements] load failed: $e');
    }
  }

  Future<void> _loadProgress() async {
    await _repository.init();
    final storage = createStorageService();
    await storage.init();
    final unlocked = await storage.getUnlockedLevel();
    final completed = await storage.getCompletedLevelsCount();
    if (mounted) {
      setState(() {
        _unlockedLevel = unlocked;
        _completedLevels = completed;
        _isLoading = false;
      });
    }
  }

  Future<DailyRewardStatus?> _loadDailyReward() async {
    try {
      final status = await DailyRewardService.instance.load();
      if (mounted) setState(() => _daily = status);
      return status;
    } catch (e) {
      debugPrint('[DailyReward] load failed: $e');
      return null;
    }
  }

  Future<void> _openDailyReward() async {
    if (_dailyOpen) return;
    _dailyOpen = true;
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    try {
      final status = await _loadDailyReward();
      if (status == null || !mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (_) => DailyRewardDialog(status: status),
      );
      await _loadDailyReward();
    } finally {
      _dailyOpen = false;
    }
  }

  void _navigateToAchievements() {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    Navigator.pushNamed(context, '/achievements');
  }

  void _navigateToHowToPlay() {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    Navigator.pushNamed(context, '/how_to_play');
  }

  void _navigateToGame() {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    Navigator.pushNamed(
      context,
      '/game',
      arguments: {'levelNumber': _unlockedLevel},
    );
  }

  void _navigateToLevelSelect() {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    Navigator.pushNamed(context, '/level_select');
  }

  void _navigateToSettings() {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    Navigator.pushNamed(context, '/settings');
  }

  void _openLeaderboard() {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/leaderboard'),
        builder: (_) => const LeaderboardScreen(),
      ),
    );
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF6C7FF8),
        body: Stack(
          children: [
            const Positioned.fill(child: GameBackground(turning: true)),
            SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: LayoutBuilder(builder: _buildContent),
                      ),
                    ),
                  ),
                  // Space is held from the start, so buttons don't jump under
                  // the player's finger when the ad loads.
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 60),
                    child: const BannerAdWidget(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _enter(int order, Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return child
        .animate(delay: (350 + order * 90).ms)
        .fadeIn(duration: 260.ms)
        .scaleXY(
          begin: 0.6,
          end: 1,
          duration: 480.ms,
          curve: Curves.easeOutBack,
        );
  }

  Widget _buildContent(BuildContext context, BoxConstraints box) {
    final compact = box.maxHeight < 600;
    final side = compact ? 68.0 : 82.0;
    final gap = compact ? 10.0 : 20.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Row(
            children: [
              _SettingsButton(onTap: _navigateToSettings),
              const Spacer(),
              const CoinChip(),
            ],
          ),
          const Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: FittedBox(child: HomeLogo()),
            ),
          ),
          Row(
            children: [
              _enter(0, _buildDailyReward(side)),
              const Spacer(),
              _enter(
                1,
                _HomeTile(
                  size: Size.square(side),
                  colors: ChunkyColors.teal,
                  icon: Icons.school_rounded,
                  label: 'How to Play',
                  onTap: _navigateToHowToPlay,
                ),
              ),
            ],
          ),
          SizedBox(height: gap),
          _enter(2, _buildPlayButton(compact ? 72 : 88)),
          SizedBox(height: gap),
          Row(
            children: [
              for (final (i, tile) in [
                (
                  ChunkyColors.indigo,
                  Icons.grid_view_rounded,
                  'Levels',
                  _navigateToLevelSelect,
                ),
                (
                  ChunkyColors.violet,
                  Icons.emoji_events_rounded,
                  'Achievements',
                  _navigateToAchievements,
                ),
                (
                  ChunkyColors.indigo,
                  Icons.leaderboard_rounded,
                  'Leaderboard',
                  _openLeaderboard,
                ),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _enter(
                    3 + i,
                    _Badged(
                      badge: tile.$3 == 'Achievements' && _claimable > 0
                          ? Text(
                              '$_claimable',
                              textScaler: TextScaler.noScaling,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.1,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            )
                          : null,
                      child: _HomeTile(
                        size: Size(double.infinity, compact ? 76 : 92),
                        colors: tile.$1,
                        icon: tile.$2,
                        label: tile.$3,
                        semanticLabel:
                            tile.$3 == 'Achievements' && _claimable > 0
                            ? 'Achievements, $_claimable ready to claim'
                            : null,
                        onTap: tile.$4,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: gap),
          _buildProgress(),
          SizedBox(height: compact ? 10 : 18),
        ],
      ),
    );
  }

  Widget _buildDailyReward(double side) {
    final ready = _daily?.canClaim ?? false;
    final tile = _HomeTile(
      size: Size.square(side),
      colors: ChunkyColors.coral,
      icon: Icons.card_giftcard_rounded,
      label: 'Daily Reward',
      semanticLabel: ready ? 'Daily Reward, ready to claim' : 'Daily Reward',
      onTap: _openDailyReward,
    );
    return AmbientLoop(
      period: const Duration(milliseconds: 2600),
      active: ready,
      // A quick shake, then a rest.
      builder: (_, loop) => AnimatedBuilder(
        animation: loop,
        builder: (_, child) {
          final t = (loop.value / 0.3).clamp(0.0, 1.0);
          return Transform.rotate(
            angle: 0.10 * (1 - t) * math.sin(t * 6 * math.pi),
            child: child,
          );
        },
        child: _Badged(
          badge: ready
              ? const Icon(
                  Icons.priority_high_rounded,
                  size: 12,
                  color: AppTheme.ink,
                )
              : null,
          child: tile,
        ),
      ),
    );
  }

  Widget _buildPlayButton(double height) {
    final button = ChunkyButton(
      colors: ChunkyColors.gold,
      radius: height * 0.36,
      label: 'Play, level $_unlockedLevel',
      onTap: _isLoading ? null : _navigateToGame,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.play_arrow_rounded,
                size: height * 0.55,
                color: AppTheme.ink,
              ),
              const SizedBox(width: 6),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Play',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w400,
                      fontSize: height * 0.36,
                      height: 1.1,
                      color: AppTheme.ink,
                    ),
                  ),
                  Text(
                    'Level $_unlockedLevel',
                    style: TextStyle(
                      fontSize: height * 0.17,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF5E3A00),
                    ),
                  ),
                ],
              ),
              SizedBox(width: height * 0.18),
            ],
          ),
        ),
      ),
    );
    return FractionallySizedBox(
      widthFactor: 0.78,
      child: SizedBox(
        height: height,
        child: AmbientLoop(
          period: const Duration(milliseconds: 2800),
          builder: (_, loop) => AnimatedBuilder(
            animation: loop,
            builder: (_, child) => Transform.scale(
              scale: 1 + 0.018 * (1 - math.cos(4 * math.pi * loop.value)),
              child: child,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                button,
                IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 13),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(height * 0.36 - 4),
                      child: CustomPaint(painter: _ShinePainter(loop)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress() {
    final progress = (_completedLevels / _totalLevels).clamp(0.0, 1.0);
    return Semantics(
      label: '$_completedLevels of $_totalLevels levels completed',
      excludeSemantics: true,
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress),
                duration: Duration(
                  milliseconds: MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : 900,
                ),
                curve: Curves.easeOutCubic,
                builder: (_, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 10,
                  backgroundColor: const Color(0x552A379F),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppTheme.coinGold,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '$_completedLevels / $_totalLevels',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gold dot on a tile's corner while something is waiting there.
class _Badged extends StatelessWidget {
  final Widget? badge;
  final Widget child;

  const _Badged({required this.badge, required this.child});

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      if (badge != null)
        Positioned(
          top: -5,
          right: -5,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Container(
                constraints: const BoxConstraints(minWidth: 22),
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: AppTheme.coinGold,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
                child: Center(widthFactor: 1, child: badge),
              ),
            ),
          ),
        ),
    ],
  );
}

class _HomeTile extends StatelessWidget {
  final Size size;
  final ChunkyColors colors;
  final IconData icon;
  final String label;
  final String? semanticLabel;
  final VoidCallback onTap;

  const _HomeTile({
    required this.size,
    required this.colors,
    required this.icon,
    required this.label,
    this.semanticLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: size,
      child: ChunkyButton(
        colors: colors,
        radius: 22,
        label: semanticLabel ?? label,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: size.height * 0.42,
              color: Colors.white,
              shadows: [
                Shadow(color: colors.lip, offset: const Offset(0, 2.5)),
              ],
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontWeight: FontWeight.w400,
                    fontSize: 14,
                    height: 1.1,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Settings control for the top bar.
class _SettingsButton extends StatelessWidget {
  final VoidCallback onTap;

  const _SettingsButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Settings',
      child: SizedBox(
        width: 50,
        height: 52,
        child: ChunkyButton(
          colors: ChunkyColors.indigo,
          radius: 17,
          label: 'Settings',
          onTap: onTap,
          child: const Icon(
            Icons.settings_rounded,
            size: 24,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Light band that crosses the Play button once per loop.
class _ShinePainter extends CustomPainter {
  final Animation<double> loop;

  _ShinePainter(this.loop) : super(repaint: loop);

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value / 0.45;
    if (t <= 0 || t >= 1) return;
    final band = size.height * 0.55;
    final x = -band * 2 + (size.width + band * 3) * t;
    canvas.drawPath(
      Path()
        ..moveTo(x + band * 0.6, 0)
        ..lineTo(x + band * 1.6, 0)
        ..lineTo(x + band, size.height)
        ..lineTo(x, size.height)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.32),
    );
  }

  @override
  bool shouldRepaint(_ShinePainter old) => false;
}
