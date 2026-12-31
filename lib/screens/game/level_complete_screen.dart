import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/chunky_button.dart';
import '../../widgets/circle_button.dart';
import '../../widgets/coin_3d.dart';
import '../../widgets/coin_flight.dart';
import '../../widgets/economy_chips.dart';
import '../../widgets/game_ui.dart';
import 'victory_art.dart';

enum _DoubleState { offered, loading, claimed, failed }

/// Full-screen celebration shown after a level is won: the stars slam in, then
/// a treasure chest drops, opens and sends its coins to the counter.
class LevelCompleteScreen extends StatefulWidget {
  final int levelNumber;
  final int moveCount;

  /// 1-3, one per heart left.
  final int stars;

  /// Coins already added for this win; 0 hides the coin chip and the offer.
  final int coinsEarned;

  /// Null on the last level.
  final VoidCallback? onNextLevel;
  final VoidCallback onHome;

  /// System back.
  final VoidCallback onBack;

  /// Shows a rewarded ad and adds [coinsEarned] once more. Resolves to false
  /// when no reward was earned.
  final Future<bool> Function() onDoubleCoins;

  const LevelCompleteScreen({
    super.key,
    required this.levelNumber,
    required this.moveCount,
    required this.stars,
    required this.coinsEarned,
    required this.onNextLevel,
    required this.onHome,
    required this.onBack,
    required this.onDoubleCoins,
  });

  @override
  State<LevelCompleteScreen> createState() => _LevelCompleteScreenState();
}

class _LevelCompleteScreenState extends State<LevelCompleteScreen>
    with TickerProviderStateMixin {
  /// Stars slam in, the chest drops and opens (see [VictoryTimes]).
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: VictoryTimes.total.round()),
  );

  /// The chest jumps again when the coins are doubled.
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  final GlobalKey _chestKey = GlobalKey();
  bool _started = false;
  bool _still = false;
  bool _coinsSent = false;
  int _starsLanded = 0;
  bool _chestLanded = false;
  _DoubleState _double = _DoubleState.offered;

  @override
  void initState() {
    super.initState();
    _show.addListener(_onShow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    if (_still) {
      _coinsSent = true;
      CoinFlight.releaseLater(widget.coinsEarned);
      if (widget.coinsEarned > 0) AudioService.instance.play(GameSound.coin);
      _show.value = 1;
    } else {
      _show.forward();
    }
  }

  @override
  void dispose() {
    // Left before the chest opened: show the coins right away.
    if (!_coinsSent) CoinFlight.releaseLater(widget.coinsEarned);
    _show.dispose();
    _hop.dispose();
    super.dispose();
  }

  /// Taps and coins, timed to the show.
  void _onShow() {
    if (_still) return;
    final ms = _show.value * VictoryTimes.total;
    while (_starsLanded < widget.stars &&
        ms >= VictoryTimes.starLands(_starsLanded)) {
      _starsLanded++;
      HapticService.lightImpact();
    }
    if (!_chestLanded && ms >= VictoryTimes.chestLand) {
      _chestLanded = true;
      HapticService.mediumImpact();
    }
    if (!_coinsSent && ms >= VictoryTimes.chestOpen + 120) {
      _coinsSent = true;
      _flyCoins(held: true);
    }
  }

  void _flyCoins({required bool held}) => CoinFlight.fly(
    context,
    coins: widget.coinsEarned,
    from: CoinFlight.centerOf(_chestKey.currentContext),
    held: held,
  );

  Future<void> _doubleCoins() async {
    if (_double == _DoubleState.loading || _double == _DoubleState.claimed) {
      return;
    }
    setState(() => _double = _DoubleState.loading);
    final earned = await widget.onDoubleCoins();
    if (!mounted) return;
    if (earned) {
      _flyCoins(held: false);
      if (!_still) _hop.forward(from: 0);
    }
    setState(
      () => _double = earned ? _DoubleState.claimed : _DoubleState.failed,
    );
  }

  /// Buttons spring up one after another. They work from the first moment,
  /// so nobody has to wait for the show.
  Widget _enter(int order, Widget child) {
    if (_still) return child;
    return child
        .animate(delay: (300 + order * 110).ms)
        .fadeIn(duration: 220.ms)
        .slideY(
          begin: 0.6,
          end: 0,
          duration: 520.ms,
          curve: Curves.easeOutBack,
        );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: AppTheme.accent,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const RepaintBoundary(child: VictoryBackground()),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: _buildContent(constraints.maxHeight),
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CircleButton(
                          icon: Icons.home_rounded,
                          tooltip: 'Home',
                          onTap: widget.onHome,
                        ),
                        const CoinChip(),
                      ],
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

  Widget _buildContent(double height) {
    final claimed = _double == _DoubleState.claimed;
    final coins = widget.coinsEarned * (claimed ? 2 : 1);
    final small = height < 640;
    final stars = (height * 0.16).clamp(66.0, 150.0).toDouble();
    final chest = (height * (small ? 0.23 : 0.26))
        .clamp(96.0, 240.0)
        .toDouble();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(
        children: [
          SizedBox(height: small ? 50 : 58),
          const Spacer(),
          Semantics(
            label: '${widget.stars} of 3 stars',
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(double.infinity, stars),
                painter: StarsPainter(stars: widget.stars, show: _show),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _buildTitle(small),
          const SizedBox(height: 2),
          Text(
            'All arrows escaped in ${widget.moveCount} '
            '${widget.moveCount == 1 ? 'move' : 'moves'}!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          SizedBox(height: small ? 2 : 14),
          if (widget.coinsEarned > 0) ...[
            SizedBox(
              key: _chestKey,
              height: chest,
              width: double.infinity,
              child: AmbientLoop(
                period: const Duration(milliseconds: 2600),
                builder: (_, glitter) => RepaintBoundary(
                  child: CustomPaint(
                    painter: ChestPainter(
                      show: _show,
                      hop: _hop,
                      glitter: glitter,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: small ? 4 : 10),
            _CoinsChip(coins: coins, doubled: claimed, still: _still),
          ],
          const Spacer(),
          SizedBox(height: small ? 8 : 18),
          if (widget.onNextLevel != null) ...[
            _enter(
              0,
              ChunkyTextButton(
                label: 'Next Level',
                height: small ? 58 : 70,
                fontSize: small ? 20 : 23,
                trailing: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 26,
                  color: AppTheme.ink,
                ),
                onTap: widget.onNextLevel,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (widget.coinsEarned > 0)
            _enter(
              1,
              Column(
                children: [
                  _buildDoubleButton(small ? 54 : 64),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: _double == _DoubleState.failed
                        ? const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'No ad available right now. Please try again.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
          SizedBox(height: small ? 6 : 16),
        ],
      ),
    );
  }

  Widget _buildTitle(bool small) {
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        'Level ${widget.levelNumber} Complete!',
        style: TextStyle(
          fontSize: small ? 34 : 40,
          height: 1.15,
          fontFamily: AppTheme.displayFont,
          fontWeight: FontWeight.w400,
          color: Colors.white,
          shadows: const [
            Shadow(color: Color(0xFF262C8C), offset: Offset(0, 4)),
          ],
        ),
      ),
    );
    if (_still) return title;
    return title
        .animate()
        .fadeIn(duration: 160.ms)
        .scaleXY(
          begin: 0.3,
          end: 1,
          duration: 700.ms,
          curve: Curves.elasticOut,
        );
  }

  Widget _buildDoubleButton(double height) {
    final Widget button = switch (_double) {
      _DoubleState.loading => ChunkyTextButton(
        label: 'Loading ad...',
        colors: ChunkyColors.violet,
        height: height,
        onTap: null,
      ),
      _DoubleState.claimed => ChunkyTextButton(
        label: 'Coins doubled!',
        icon: Icons.check_circle_rounded,
        colors: ChunkyColors.violet,
        height: height,
        onTap: null,
      ),
      _DoubleState.offered || _DoubleState.failed => ChunkyTextButton(
        label: '2x Coins',
        semanticLabel: '2x Coins, Watch Ad',
        icon: Icons.smart_display_rounded,
        trailing: const Coin3D(size: 28),
        colors: ChunkyColors.violet,
        height: height,
        onTap: _doubleCoins,
      ),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      // Offered and failed look the same, so they share a key.
      child: KeyedSubtree(
        key: ValueKey(
          _double == _DoubleState.failed ? _DoubleState.offered : _double,
        ),
        child: button,
      ),
    );
  }
}

/// "+3" under the chest: counts up as it opens, and again when doubled.
class _CoinsChip extends StatelessWidget {
  final int coins;
  final bool doubled;
  final bool still;

  const _CoinsChip({
    required this.coins,
    required this.doubled,
    required this.still,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 5, 18, 5),
      decoration: const ShapeDecoration(
        color: Color(0x591B2263),
        shape: StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Coin3D(size: 30),
          const SizedBox(width: 8),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: still ? coins : 0, end: coins),
            duration: Duration(
              milliseconds: still
                  ? 0
                  : doubled
                  ? 600
                  : VictoryTimes.total.round(),
            ),
            // The first count waits for the chest.
            curve: doubled
                ? Curves.easeOut
                : const Interval(
                    VictoryTimes.chestOpen / VictoryTimes.total,
                    1,
                    curve: Curves.easeOut,
                  ),
            builder: (_, value, _) => Text(
              '+$value',
              style: const TextStyle(
                fontSize: 22,
                fontFamily: AppTheme.displayFont,
                fontWeight: FontWeight.w400,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
