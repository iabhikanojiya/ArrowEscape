import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../services/achievements/achievement_service.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/coin_3d.dart';
import '../../widgets/coin_flight.dart';
import '../../widgets/game_star.dart';

const Color _goldDeep = Color(0xFFE89B1C);
const Color _navy = Color(0xFF1B2263);

/// Picks an icon from the world title so new worlds still get a fitting one.
IconData _iconFor(AchievementDef def) {
  if (def.kind == AchievementKind.firstLevel) return Icons.flag_rounded;
  final t = def.title.toLowerCase();
  if (t.contains('nature')) return Icons.eco_rounded;
  if (t.contains('animal')) return Icons.pets_rounded;
  if (t.contains('object')) return Icons.lightbulb_rounded;
  if (t.contains('landmark')) return Icons.account_balance_rounded;
  if (t.contains('multi') || t.contains('combination')) {
    return Icons.auto_awesome_mosaic_rounded;
  }
  if (t.contains('pattern')) return Icons.blur_on_rounded;
  if (t.contains('shape')) return Icons.category_rounded;
  if (t.contains('ultimate')) return Icons.diamond_rounded;
  if (t.contains('master')) return Icons.military_tech_rounded;
  if (t.contains('expert')) return Icons.psychology_rounded;
  return Icons.star_rounded;
}

/// Scrolling content of the Achievements screen. Stateless about storage: the parent
/// loads [achievements] and performs claims through [onClaim].
class AchievementsView extends StatefulWidget {
  final List<AchievementStatus> achievements;
  final Set<String> claimingIds;

  /// Also gets the claim button's position, where the coins fly out.
  final void Function(AchievementStatus achievement, Offset? from) onClaim;

  const AchievementsView({
    super.key,
    required this.achievements,
    required this.claimingIds,
    required this.onClaim,
  });

  @override
  State<AchievementsView> createState() => _AchievementsViewState();
}

class _AchievementsViewState extends State<AchievementsView> {
  /// Locked worlds shown before the "show more" toggle.
  static const int _lockedPreview = 3;
  bool _showAllLocked = false;

  /// Just claimed: their gold rows fold away instead of vanishing.
  final Map<String, AchievementStatus> _leaving = {};

  @override
  void didUpdateWidget(AchievementsView old) {
    super.didUpdateWidget(old);
    if (MediaQuery.disableAnimationsOf(context)) return;
    final claimed = {
      for (final a in widget.achievements)
        if (a.state == AchievementState.claimed) a.def.id,
    };
    for (final a in old.achievements) {
      if (a.state == AchievementState.claimable && claimed.contains(a.def.id)) {
        _leaving[a.def.id] = a;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final achievements = widget.achievements;
    final ready = <AchievementStatus>[];
    final inProgress = <AchievementStatus>[];
    final locked = <AchievementStatus>[];
    final done = <AchievementStatus>[];
    for (final a in achievements) {
      final gone = _leaving[a.def.id];
      if (gone != null) ready.add(gone);
      switch (a.state) {
        case AchievementState.claimable:
          ready.add(a);
        case AchievementState.claimed:
          done.add(a);
        case AchievementState.locked:
          (a.completedLevels > 0 || a.def.kind == AchievementKind.firstLevel
                  ? inProgress
                  : locked)
              .add(a);
      }
    }

    var order = 0;
    Widget appear(Widget child, {Key? key}) => child
        .animate(key: key, delay: (35 * (order++).clamp(0, 8)).ms)
        .fadeIn(duration: 320.ms)
        .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic);

    Widget card(AchievementStatus a) => appear(
      _AchievementCard(
        key: ValueKey(a.def.id),
        status: a,
        claiming: widget.claimingIds.contains(a.def.id),
        onClaim: (from) => widget.onClaim(a, from),
      ),
      key: ValueKey('${a.state.name}_${a.def.id}'),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      children: [
        appear(_TrophyHero(achievements: achievements)),
        if (ready.isNotEmpty) ...[
          _SectionHeader(
            label: 'READY TO CLAIM',
            count: ready.length - _leaving.length,
            color: _goldDeep,
            icon: Icons.redeem_rounded,
          ),
          for (final a in ready)
            _FoldAway(
              key: ValueKey('ready_${a.def.id}'),
              folded: _leaving.containsKey(a.def.id),
              onFolded: () => setState(() => _leaving.remove(a.def.id)),
              child: card(a),
            ),
        ],
        if (inProgress.isNotEmpty) ...[
          _SectionHeader(
            label: 'IN PROGRESS',
            count: inProgress.length,
            color: AppTheme.accent,
            icon: Icons.trending_up_rounded,
          ),
          for (final a in inProgress) card(a),
        ],
        if (locked.isNotEmpty) ...[
          _SectionHeader(
            label: 'LOCKED',
            count: locked.length,
            color: AppTheme.subtleText,
            icon: Icons.lock_rounded,
          ),
          for (final a in _showAllLocked ? locked : locked.take(_lockedPreview))
            card(a),
          if (locked.length > _lockedPreview)
            _ShowMoreButton(
              expanded: _showAllLocked,
              hiddenCount: locked.length - _lockedPreview,
              onTap: () => setState(() => _showAllLocked = !_showAllLocked),
            ),
        ],
        if (done.isNotEmpty) ...[
          _SectionHeader(
            label: 'COMPLETED',
            count: done.length,
            color: const Color(0xFF22C55E),
            icon: Icons.verified_rounded,
          ),
          for (final a in done) card(a),
        ],
      ],
    );
  }
}

/// Shrinks and fades its child out once [folded] turns true.
class _FoldAway extends StatelessWidget {
  final bool folded;
  final VoidCallback onFolded;
  final Widget child;

  const _FoldAway({
    super.key,
    required this.folded,
    required this.onFolded,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: folded,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: folded ? 0 : 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeInOutCubic,
          onEnd: () {
            if (folded) onFolded();
          },
          builder: (_, open, child) => ClipRect(
            clipper: open == 1 ? const _NoClip() : null,
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: open,
              child: Opacity(opacity: open, child: child),
            ),
          ),
          child: child,
        ),
      );
}

/// Leaves room for shadows while nothing is folding.
class _NoClip extends CustomClipper<Rect> {
  const _NoClip();

  @override
  Rect getClip(Size size) => (Offset.zero & size).inflate(40);

  @override
  bool shouldReclip(_NoClip old) => false;
}

/// Text outline, so labels stay readable on any fill.
List<Shadow> _outlined(Color color, double width) => [
  for (var i = 0; i < 8; i++)
    Shadow(color: color, offset: Offset.fromDirection(i * math.pi / 4, width)),
  Shadow(color: color, offset: Offset(0, width * 2)),
];

/// Chunky dark progress bar with its numbers inside.
class _ProgressBar extends StatelessWidget {
  final int done;
  final int total;
  final List<Color> colors;

  const _ProgressBar({
    required this.done,
    required this.total,
    this.colors = const [Color(0xFF7BF0C4), Color(0xFF17B892)],
  });

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return Container(
      height: 26,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _navy,
        borderRadius: BorderRadius.circular(9),
        boxShadow: const [
          BoxShadow(color: Color(0x80FFFFFF), offset: Offset(0, 2)),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 800,
            ),
            curve: Curves.easeOutCubic,
            builder: (_, filled, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: filled,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [colors[0], colors[0], colors[1], colors[1]],
                    stops: const [0, 0.45, 0.45, 1],
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Text(
              '$done / $total',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 14,
                height: 1.1,
                fontFamily: AppTheme.displayFont,
                fontWeight: FontWeight.w400,
                color: Colors.white,
                shadows: _outlined(_navy, 1.2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark square with a light icon at the start of each row.
class _IconPlate extends StatelessWidget {
  final IconData icon;
  static const double size = 54;

  const _IconPlate({required this.icon});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: const Color(0xFF39448F),
      borderRadius: BorderRadius.circular(size * 0.24),
    ),
    child: Icon(icon, size: size * 0.6, color: const Color(0xFFDDE3FF)),
  );
}

/// Floating trophy with overall progress and the coins waiting to be claimed.
class _TrophyHero extends StatelessWidget {
  final List<AchievementStatus> achievements;

  const _TrophyHero({required this.achievements});

  @override
  Widget build(BuildContext context) {
    final total = achievements.length;
    final earned = achievements
        .where((a) => a.state != AchievementState.locked)
        .length;
    final waiting = achievements
        .where((a) => a.state == AchievementState.claimable)
        .fold<int>(0, (sum, a) => sum + a.def.reward);
    return Column(
      children: [
        ExcludeSemantics(
          child: SizedBox(
            width: 230,
            height: 124,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [Color(0x33FFE27A), Color(0x00FFE27A)],
                    ),
                  ),
                  child: SizedBox.expand(),
                ),
                const Positioned(
                  left: 18,
                  top: 50,
                  child: GameStar(size: 38, earned: true),
                ),
                const Positioned(
                  right: 18,
                  top: 50,
                  child: GameStar(size: 38, earned: true),
                ),
                AmbientLoop(
                  period: const Duration(milliseconds: 2800),
                  builder: (_, loop) => AnimatedBuilder(
                    animation: loop,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(0, math.sin(loop.value * math.pi * 2) * 4),
                      child: child,
                    ),
                    child: Icon(
                      Icons.emoji_events_rounded,
                      size: 112,
                      color: const Color(0xFFFFD04A),
                      shadows: _outlined(const Color(0xFFA85A00), 2.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$earned of $total unlocked',
            style: const TextStyle(
              fontSize: 25,
              fontFamily: AppTheme.displayFont,
              fontWeight: FontWeight.w400,
              color: Colors.white,
              shadows: [Shadow(color: _navy, offset: Offset(0, 2.5))],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: _ProgressBar(
            done: earned,
            total: total,
            colors: const [Color(0xFFFFE27A), Color(0xFFF9A826)],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          waiting > 0
              ? '$waiting coins ready to claim'
              : earned == total
              ? 'Every achievement collected!'
              : 'Clear a world to earn +${AchievementService.categoryReward}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _SectionHeader({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 24, 2, 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Icon(icon, size: 15, color: Colors.white),
          ),
          const SizedBox(width: 9),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 17,
                  fontFamily: AppTheme.displayFont,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.6,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: _navy.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One row of the list. When the reward is ready the whole row turns gold and
/// becomes the claim button.
class _AchievementCard extends StatelessWidget {
  final AchievementStatus status;
  final bool claiming;
  final ValueChanged<Offset?> onClaim;

  const _AchievementCard({
    super.key,
    required this.status,
    required this.claiming,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final def = status.def;
    final ready = status.state == AchievementState.claimable;
    final claimed = status.state == AchievementState.claimed;
    final untouched =
        status.state == AchievementState.locked &&
        status.completedLevels == 0 &&
        def.kind == AchievementKind.category;

    final (fill, edge, ink) = ready
        ? (
            const [Color(0xFFFFE680), Color(0xFFFFC93A)],
            const Color(0xFFC26F00),
            const Color(0xFF7A3B00),
          )
        : claimed
        ? (
            const [Color(0xFFC9F4E7), Color(0xFFB5EBDB)],
            const Color(0xFF7CC9B5),
            const Color(0xFF0B5E53),
          )
        : (
            const [Color(0xFFC6D0FB), Color(0xFFB9C5F7)],
            const Color(0xFF8E9DE0),
            const Color(0xFF2F3A78),
          );

    final coinKey = GlobalObjectKey('coins_${def.id}');
    final row = Container(
      height: 88,
      padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: fill,
        ),
        borderRadius: BorderRadius.circular(20),
        border: ready ? Border.all(color: edge, width: 3) : null,
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 5))],
      ),
      child: Row(
        children: [
          if (ready || claimed)
            _Check(size: ready ? 54 : 48)
          else
            _IconPlate(icon: untouched ? Icons.lock_rounded : _iconFor(def)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    def.title,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 17,
                      height: 1.15,
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w400,
                      color: ink,
                    ),
                  ),
                ),
                SizedBox(height: ready ? 1 : 6),
                if (ready)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      // Room for the outline.
                      padding: const EdgeInsets.fromLTRB(2, 2, 2, 4),
                      child: Text(
                        'CLAIM REWARD!',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: 25,
                          height: 1.1,
                          fontFamily: AppTheme.displayFont,
                          fontWeight: FontWeight.w400,
                          color: Colors.white,
                          shadows: _outlined(ink, 1.7),
                        ),
                      ),
                    ),
                  )
                else if (claimed)
                  Text(
                    'CLAIMED',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: ink.withValues(alpha: 0.8),
                    ),
                  )
                else
                  _ProgressBar(
                    done: status.completedLevels,
                    total: def.totalLevels,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Opacity(
            opacity: claimed ? 0.55 : 1,
            child: _RewardPicture(key: coinKey, reward: def.reward, ink: ink),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Semantics(
        button: ready,
        excludeSemantics: true,
        label: ready
            ? '${def.title}, claim ${def.reward} coins'
            : claimed
            ? '${def.title}, claimed'
            : '${def.title}, ${status.completedLevels} of '
                  '${def.totalLevels} levels, reward ${def.reward} coins',
        onTap: ready && !claiming
            ? () => onClaim(CoinFlight.centerOf(coinKey.currentContext))
            : null,
        child: ready
            ? PressScale(
                enabled: !claiming,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: claiming
                      ? null
                      : () => onClaim(
                          CoinFlight.centerOf(coinKey.currentContext),
                        ),
                  child: _Shine(child: row),
                ),
              )
            : row,
      ),
    );
  }
}

/// Coin pile with the amount written over it.
class _RewardPicture extends StatelessWidget {
  final int reward;
  final Color ink;

  const _RewardPicture({super.key, required this.reward, required this.ink});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 76,
    height: 78,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        const CoinStack(size: 66),
        Positioned(
          bottom: 2,
          child: Text(
            '$reward',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: 23,
              height: 1.1,
              fontFamily: AppTheme.displayFont,
              fontWeight: FontWeight.w400,
              color: Colors.white,
              shadows: _outlined(const Color(0xFF6B3300), 1.7),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Thick green tick with a dark edge.
class _Check extends StatelessWidget {
  final double size;

  const _Check({required this.size});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 54,
    child: Center(
      child: CustomPaint(
        size: Size.square(size),
        painter: const _CheckPainter(),
      ),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final tick = Path()
      ..moveTo(w * 0.18, w * 0.50)
      ..lineTo(w * 0.40, w * 0.72)
      ..lineTo(w * 0.82, w * 0.26);
    void stroke(Color color, double width, double dy) => canvas.drawPath(
      tick.shift(Offset(0, dy)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    stroke(const Color(0xFF0B5E53), w * 0.30, w * 0.05);
    stroke(const Color(0xFF17AE72), w * 0.19, 0);
    stroke(const Color(0xFF7BF0A8), w * 0.07, -w * 0.035);
  }

  @override
  bool shouldRepaint(_CheckPainter old) => false;
}

/// A band of light crosses the row every few seconds.
class _Shine extends StatelessWidget {
  final Widget child;

  const _Shine({required this.child});

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      Positioned.fill(
        child: IgnorePointer(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AmbientLoop(
              period: const Duration(milliseconds: 2800),
              builder: (_, loop) => CustomPaint(painter: _ShinePainter(loop)),
            ),
          ),
        ),
      ),
    ],
  );
}

class _ShinePainter extends CustomPainter {
  final Animation<double> loop;

  _ShinePainter(this.loop) : super(repaint: loop);

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value / 0.4;
    if (t <= 0 || t >= 1) return;
    final h = size.height;
    final x = -h + (size.width + h) * t;
    canvas.drawPath(
      Path()
        ..moveTo(x + h * 0.4, 0)
        ..lineTo(x + h * 0.85, 0)
        ..lineTo(x + h * 0.45, h)
        ..lineTo(x, h)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.38),
    );
  }

  @override
  bool shouldRepaint(_ShinePainter old) => false;
}

/// Short, non-blocking "achievement claimed" toast near the top of the screen.
class AchievementToast {
  static OverlayEntry? _entry;

  static void show(
    BuildContext context, {
    required String title,
    required int coins,
  }) {
    _entry?.remove();
    final entry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 64,
        left: 24,
        right: 24,
        child: IgnorePointer(
          child: Center(
            child: _ToastCard(title: title, coins: coins)
                .animate()
                .fadeIn(duration: 220.ms)
                .slideY(begin: -0.4, end: 0, curve: Curves.easeOutBack)
                .then(delay: 1500.ms)
                .fadeOut(duration: 300.ms),
          ),
        ),
      ),
    );
    _entry = entry;
    Overlay.of(context).insert(entry);
    Future.delayed(const Duration(milliseconds: 2100), () {
      if (_entry == entry) {
        entry.remove();
        _entry = null;
      }
    });
  }
}

class _ToastCard extends StatelessWidget {
  final String title;
  final int coins;

  const _ToastCard({required this.title, required this.coins});

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.coinGold, width: 2),
          boxShadow: [
            const BoxShadow(color: Color(0xFFC26F00), offset: Offset(0, 4)),
            BoxShadow(
              color: AppTheme.ink.withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: AppTheme.coinGold,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.emoji_events_rounded,
                size: 22,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ACHIEVEMENT CLAIMED',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: AppTheme.subtleText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w400,
                      color: AppTheme.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Text(
              '+$coins',
              style: const TextStyle(
                fontSize: 17,
                fontFamily: AppTheme.displayFont,
                fontWeight: FontWeight.w400,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(width: 3),
            const Coin3D(size: 24),
          ],
        ),
      ),
    );
  }
}

class _ShowMoreButton extends StatelessWidget {
  final bool expanded;
  final int hiddenCount;
  final VoidCallback onTap;

  const _ShowMoreButton({
    required this.expanded,
    required this.hiddenCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: AppTheme.accent,
          backgroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: Icon(
          expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
          size: 20,
        ),
        label: Text(
          expanded ? 'Show less' : 'Show $hiddenCount more',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
