import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../services/play_games_service.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/chunky_button.dart';
import '../../widgets/coin_3d.dart';
import '../../widgets/economy_chips.dart';
import '../../widgets/game_background.dart';
import '../../widgets/game_ui.dart';

const Color _navy = Color(0xFF1B2263);

/// 12345 as "12,345".
String _grouped(int n) => n.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => ',',
    );

enum _Phase { loading, ready, signedOut, failed }

/// The "Coins Earned" ranking from Google Play Games in the game's own look:
/// a podium for the best three, everyone else below, the player pinned at the
/// bottom.
class LeaderboardScreen extends StatefulWidget {
  /// Replaceable in tests.
  final Future<bool> Function()? signIn;
  final Future<LeaderboardPage?> Function(LeaderboardRange range)? load;

  const LeaderboardScreen({super.key, this.signIn, this.load});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  final Map<LeaderboardRange, LeaderboardPage> _pages = {};
  final Set<LeaderboardRange> _loading = {};
  LeaderboardRange _range = LeaderboardRange.allTime;
  bool _signedOut = false;

  _Phase get _phase {
    if (_pages.containsKey(_range)) return _Phase.ready;
    if (_loading.contains(_range)) return _Phase.loading;
    return _signedOut ? _Phase.signedOut : _Phase.failed;
  }

  @override
  void initState() {
    super.initState();
    _loading.add(_range);
    unawaited(_fetch(_range));
  }

  Future<void> _load(LeaderboardRange range) async {
    if (_loading.contains(range)) return;
    setState(() => _loading.add(range));
    await _fetch(range);
  }

  Future<void> _fetch(LeaderboardRange range) async {
    final games = PlayGamesService.instance;
    final signedIn = await (widget.signIn ?? games.signIn)();
    if (!mounted) return;
    final page =
        signedIn ? await (widget.load ?? games.loadLeaderboard)(range) : null;
    if (!mounted) return;
    setState(() {
      _loading.remove(range);
      _signedOut = !signedIn;
      // A failed refresh keeps the list that is already showing.
      if (page != null) _pages[range] = page;
    });
  }

  void _tapSound() {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
  }

  void _select(LeaderboardRange range) {
    if (range == _range) return;
    _tapSound();
    setState(() => _range = range);
    if (!_pages.containsKey(range)) _load(range);
  }

  @override
  Widget build(BuildContext context) {
    final page = _pages[_range];
    final me = page?.me;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.accent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const GameBackground(),
            SafeArea(
              child: Column(
                children: [
                  const GameHeader(
                    title: 'Leaderboard',
                    titleColor: Colors.white,
                    trailing: CoinChip(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: _RangeSwitch(selected: _range, onSelect: _select),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: KeyedSubtree(
                        key: ValueKey((_range, _phase)),
                        child: _buildBody(page),
                      ),
                    ),
                  ),
                  if (page != null && page.entries.isNotEmpty)
                    _PinnedPlayer(me: me),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(LeaderboardPage? page) {
    switch (_phase) {
      case _Phase.loading:
        return const _LoadingCoin();
      case _Phase.signedOut:
        return _Notice(
          icon: Icons.sports_esports_rounded,
          title: 'Join the ranking',
          message: 'Sign in to Google Play Games to see how you compare.',
          buttons: [
            ChunkyTextButton(
              label: 'Sign In',
              onWhite: true,
              onTap: () => _load(_range),
            ),
          ],
        );
      case _Phase.failed:
        return _Notice(
          icon: Icons.cloud_off_rounded,
          title: 'Couldn\'t load scores',
          message: 'Check your internet connection and try again.',
          buttons: [
            ChunkyTextButton(
              label: 'Try Again',
              onWhite: true,
              onTap: () => _load(_range),
            ),
            ChunkyTextButton(
              label: 'Open Play Games',
              colors: ChunkyColors.indigo,
              height: 54,
              fontSize: 17,
              onWhite: true,
              onTap: () => PlayGamesService.instance.showLeaderboards(),
            ),
          ],
        );
      case _Phase.ready:
        final entries = page!.entries;
        if (entries.isEmpty) {
          return const _Notice(
            icon: Icons.emoji_events_rounded,
            title: 'No scores yet',
            message: 'Clear levels to earn coins and take first place!',
          );
        }
        final rest = entries.skip(3).toList();
        return RefreshIndicator(
          color: AppTheme.accent,
          onRefresh: () => _load(_range),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            itemCount: rest.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) return _Podium(entries: entries.take(3).toList());
              final row = _EntryRow(entry: rest[i - 1]);
              if (i > 8 || MediaQuery.disableAnimationsOf(context)) return row;
              return row
                  .animate(delay: (350 + i * 60).ms)
                  .fadeIn(duration: 240.ms)
                  .slideY(begin: 0.4, end: 0, curve: Curves.easeOutCubic);
            },
          ),
        );
    }
  }
}

/// Today / This Week / All Time.
class _RangeSwitch extends StatelessWidget {
  final LeaderboardRange selected;
  final ValueChanged<LeaderboardRange> onSelect;

  const _RangeSwitch({required this.selected, required this.onSelect});

  static const _labels = {
    LeaderboardRange.today: 'Today',
    LeaderboardRange.week: 'This Week',
    LeaderboardRange.allTime: 'All Time',
  };

  @override
  Widget build(BuildContext context) {
    final index = LeaderboardRange.values.indexOf(selected);
    return Container(
      height: 50,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _navy.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment(index - 1.0, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              child: Container(
                margin: const EdgeInsets.only(bottom: 3),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [ChunkyColors.gold.top, ChunkyColors.gold.bottom],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: ChunkyColors.gold.lip,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final range in LeaderboardRange.values)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: range == selected,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(range),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _labels[range]!,
                            style: TextStyle(
                              fontSize: 16,
                              fontFamily: AppTheme.displayFont,
                              fontWeight: FontWeight.w400,
                              color: range == selected
                                  ? AppTheme.ink
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Best three: second, first, third.
class _Podium extends StatelessWidget {
  final List<LeaderboardEntry> entries;

  const _Podium({required this.entries});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: SizedBox(
          height: 262,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final place in const [1, 0, 2])
                Expanded(
                  child: _PodiumPlace(
                    place: place,
                    entry: place < entries.length ? entries[place] : null,
                  ),
                ),
            ],
          ),
        ),
      );
}

class _PodiumPlace extends StatelessWidget {
  /// 0 is the winner.
  final int place;
  final LeaderboardEntry? entry;

  const _PodiumPlace({required this.place, required this.entry});

  static const _heights = [112.0, 84.0, 64.0];
  static const _colors = [
    ChunkyColors.gold,
    ChunkyColors.violet,
    ChunkyColors.teal,
  ];
  static const _rings = [
    Color(0xFFFFC93A),
    Color(0xFFDCE3FF),
    Color(0xFFF0A46B),
  ];

  @override
  Widget build(BuildContext context) {
    final entry = this.entry;
    final still = MediaQuery.disableAnimationsOf(context);
    final colors = _colors[place];
    final avatar = place == 0 ? 72.0 : 58.0;

    Widget person = entry == null
        ? const SizedBox.shrink()
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (place == 0)
                AmbientLoop(
                  period: const Duration(milliseconds: 2400),
                  builder: (_, loop) => AnimatedBuilder(
                    animation: loop,
                    builder: (_, child) => Transform.translate(
                      offset:
                          Offset(0, math.sin(loop.value * math.pi * 2) * 2.5),
                      child: child,
                    ),
                    child: const CustomPaint(
                      size: Size(42, 28),
                      painter: _CrownPainter(),
                    ),
                  ),
                ),
              _Avatar(entry: entry, size: avatar, ring: _rings[place]),
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  entry.isMe ? 'You' : entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 5),
            ],
          );

    Widget block = Container(
      height: _heights[place],
      margin: const EdgeInsets.fromLTRB(3, 0, 3, 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.top, colors.bottom],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [BoxShadow(color: colors.lip, offset: const Offset(0, 6))],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${entry == null || entry.rank < 1 ? place + 1 : entry.rank}',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: place == 0 ? 44 : 32,
                  height: 1.05,
                  fontFamily: AppTheme.displayFont,
                  fontWeight: FontWeight.w400,
                  color: colors.onFace,
                ),
              ),
              if (entry != null) _Coins(entry.score, color: colors.onFace),
            ],
          ),
        ),
      ),
    );

    if (!still) {
      // Third place rises first, the winner last.
      final delay = ((2 - place) * 140).ms;
      block = block.animate(delay: delay).fadeIn(duration: 120.ms).slideY(
            begin: 0.7,
            end: 0,
            duration: 480.ms,
            curve: Curves.easeOutBack,
          );
      person = person
          .animate(delay: delay + 220.ms)
          .fadeIn(duration: 160.ms)
          .scaleXY(
            begin: 0.4,
            end: 1,
            duration: 480.ms,
            curve: Curves.easeOutBack,
          );
    }
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: entry?.spoken,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [person, block],
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final crown = Path()
      ..moveTo(w * 0.16, h * 0.86)
      ..lineTo(w * 0.08, h * 0.30)
      ..lineTo(w * 0.32, h * 0.54)
      ..lineTo(w * 0.50, h * 0.12)
      ..lineTo(w * 0.68, h * 0.54)
      ..lineTo(w * 0.92, h * 0.30)
      ..lineTo(w * 0.84, h * 0.86)
      ..close();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
        crown,
        line
          ..color = const Color(0xFFA85A00)
          ..strokeWidth = 6);
    canvas.drawPath(crown, Paint()..color = const Color(0xFFFFC93A));
    canvas.drawPath(
        crown,
        line
          ..color = const Color(0xFFFFC93A)
          ..strokeWidth = 2);
    for (final (x, color) in const [
      (0.33, Color(0xFF17B892)),
      (0.50, Color(0xFFF43F5E)),
      (0.67, Color(0xFF17B892)),
    ]) {
      canvas.drawCircle(
          Offset(w * x, h * 0.72), w * 0.055, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_CrownPainter old) => false;
}

/// Profile photo, or the first letter of the name on a colour.
class _Avatar extends StatelessWidget {
  final LeaderboardEntry entry;
  final double size;
  final Color ring;

  const _Avatar({
    required this.entry,
    required this.size,
    this.ring = Colors.white,
  });

  static const _fills = [
    Color(0xFF7B5CF0),
    Color(0xFFE2557A),
    Color(0xFF128F7E),
    Color(0xFFC96A12),
    Color(0xFF3F55D9),
  ];

  @override
  Widget build(BuildContext context) {
    final name = entry.name.trim();
    final letter = Center(
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size * 0.42,
          height: 1,
          fontFamily: AppTheme.displayFont,
          fontWeight: FontWeight.w400,
          color: Colors.white,
        ),
      ),
    );
    final photo = entry.photo;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
      child: ClipOval(
        child: ColoredBox(
          color: _fills[
              name.codeUnits.fold(0, (sum, c) => sum + c) % _fills.length],
          child: photo == null
              ? letter
              : Image.memory(
                  photo,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => letter,
                ),
        ),
      ),
    );
  }
}

class _Coins extends StatelessWidget {
  final int coins;
  final Color color;

  const _Coins(this.coins, {required this.color});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Coin3D(size: 20),
          const SizedBox(width: 5),
          Text(
            _grouped(coins),
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: 17,
              fontFamily: AppTheme.displayFont,
              fontWeight: FontWeight.w400,
              color: color,
            ),
          ),
        ],
      );
}

/// One player on a raised card; the player's own card is gold.
class _EntryRow extends StatelessWidget {
  final LeaderboardEntry entry;

  const _EntryRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final me = entry.isMe;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: entry.spoken,
      child: Container(
        height: 60,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: me
                ? const [Color(0xFFFFE680), Color(0xFFFFC93A)]
                : const [Colors.white, Color(0xFFEFF2FF)],
          ),
          borderRadius: BorderRadius.circular(19),
          boxShadow: [
            BoxShadow(
              color: me ? const Color(0xFFC26F00) : const Color(0xFFAAB6F0),
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  // Google gives no rank to private profiles.
                  entry.rank < 1 ? '–' : _grouped(entry.rank),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: 19,
                    fontFamily: AppTheme.displayFont,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            _Avatar(entry: entry, size: 42),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                me ? 'You' : entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _Coins(entry.score, color: AppTheme.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The player's own place, always in view.
class _PinnedPlayer extends StatelessWidget {
  final LeaderboardEntry? me;

  const _PinnedPlayer({required this.me});

  @override
  Widget build(BuildContext context) {
    final me = this.me;
    final child = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      decoration: BoxDecoration(
        color: _navy.withValues(alpha: 0.55),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: me != null
          ? _EntryRow(entry: me)
          : const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Center(
                child: Text(
                  'You\'re not ranked here yet. Earn coins to join!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return child
        .animate()
        .slideY(begin: 1, end: 0, duration: 380.ms, curve: Curves.easeOutCubic);
  }
}

class _LoadingCoin extends StatelessWidget {
  const _LoadingCoin();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AmbientLoop(
              period: const Duration(milliseconds: 1400),
              builder: (_, loop) => AnimatedBuilder(
                animation: loop,
                builder: (_, _) =>
                    Coin3D(size: 72, angle: loop.value * math.pi * 2),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Loading scores...',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
}

class _Notice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final List<Widget> buttons;

  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
    this.buttons = const [],
  });

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: ChunkyCard(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ChunkyIcon(
                      icon: icon,
                      colors: ChunkyColors.violet,
                      size: 72,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w400,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.subtleText,
                    ),
                  ),
                  for (final (i, button) in buttons.indexed) ...[
                    SizedBox(height: i == 0 ? 18 : 8),
                    button,
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}

extension on LeaderboardEntry {
  String get spoken => '${rank < 1 ? 'Not ranked' : 'Rank $rank'}, '
      '${isMe ? 'you' : name}, $score coins';
}
