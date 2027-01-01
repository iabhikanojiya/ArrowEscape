import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../services/audio/audio_service.dart';
import '../../services/economy/economy_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../services/leaderboard_rivals.dart';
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
    final page = signedIn
        ? await (widget.load ?? games.loadLeaderboard)(range)
        : kDebugMode && widget.signIn == null
        ? await _debugPage(range)
        : null;
    if (!mounted) return;
    setState(() {
      _loading.remove(range);
      _signedOut = !signedIn;
      // A failed refresh keeps the list that is already showing.
      if (page != null) _pages[range] = page;
    });
  }

  /// Debug builds only: the board without Play Games, which emulators often
  /// can't sign in to. Shows the rivals and the coins on this device.
  Future<LeaderboardPage> _debugPage(LeaderboardRange range) async {
    final me = LeaderboardEntry(
      rank: 1,
      name: 'You',
      score: await EconomyProvider.instance.getCoins(),
      isMe: true,
    );
    return LeaderboardRivals.blend(
      LeaderboardPage(entries: [me], me: me),
      range,
      DateTime.now(),
    );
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
            const GameBackground(glow: 0.3),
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
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          child: KeyedSubtree(
                            key: ValueKey((_range, _phase)),
                            child: _buildBody(page),
                          ),
                        ),
                        // Floats over the list.
                        if (page != null && page.entries.isNotEmpty)
                          Positioned(
                            left: 8,
                            right: 8,
                            bottom: 8,
                            child: _PinnedPlayer(me: me),
                          ),
                      ],
                    ),
                  ),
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
            // Room for the player's own bar at the end.
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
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

/// Best three on one joined podium: second, first, third.
class _Podium extends StatelessWidget {
  final List<LeaderboardEntry> entries;

  const _Podium({required this.entries});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Center(
          child: SizedBox(
            height: 312,
            width: 460,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final place in const [1, 0, 2])
                  Expanded(
                    flex: place == 0 ? 11 : 10,
                    child: _PodiumPlace(
                      place: place,
                      entry: place < entries.length ? entries[place] : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

/// Name and coins, a cup holding the player's picture, and the step it
/// stands on.
class _PodiumPlace extends StatelessWidget {
  /// 0 is the winner.
  final int place;
  final LeaderboardEntry? entry;

  const _PodiumPlace({required this.place, required this.entry});

  static const _heights = [138.0, 102.0, 74.0];
  static const _colors = [
    ChunkyColors.gold,
    ChunkyColors.coral,
    ChunkyColors.teal,
  ];

  @override
  Widget build(BuildContext context) {
    final entry = this.entry;
    final still = MediaQuery.disableAnimationsOf(context);
    final colors = _colors[place];
    final first = place == 0;
    final rank = '${entry == null || entry.rank < 1 ? place + 1 : entry.rank}';

    Widget person = entry == null
        ? const SizedBox.shrink()
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: _Coins(
                  entry.score,
                  color: first ? const Color(0xFFFFE27A) : Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: _Cup(
                  place: place,
                  entry: entry,
                  rank: rank,
                  size: first ? 118 : 100,
                ),
              ),
            ],
          );

    const round = Radius.circular(20);
    Widget step = Container(
      height: _heights[place],
      margin: const EdgeInsets.only(bottom: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // A light strip along the top reads as the step's upper face.
          colors: [
            Color.lerp(colors.top, Colors.white, 0.4)!,
            Color.lerp(colors.top, Colors.white, 0.4)!,
            colors.top,
            colors.bottom,
          ],
          stops: [0, 9 / _heights[place], 9 / _heights[place], 1],
        ),
        borderRadius: BorderRadius.only(
          topLeft: place == 2 ? Radius.zero : round,
          topRight: place == 1 ? Radius.zero : round,
          bottomLeft: place == 1 ? round : Radius.zero,
          bottomRight: place == 2 ? round : Radius.zero,
        ),
        boxShadow: [BoxShadow(color: colors.lip, offset: const Offset(0, 7))],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 2),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            rank,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: first ? 76 : 54,
              height: 1.05,
              fontFamily: AppTheme.displayFont,
              fontWeight: FontWeight.w400,
              color: Colors.white.withValues(alpha: 0.9),
              shadows: [
                Shadow(color: colors.lip, offset: const Offset(0, 3)),
              ],
            ),
          ),
        ),
      ),
    );

    if (!still) {
      // Third place rises first, the winner last.
      final delay = ((2 - place) * 140).ms;
      step = step.animate(delay: delay).fadeIn(duration: 120.ms).slideY(
            begin: 0.5,
            end: 0,
            duration: 420.ms,
            curve: Curves.easeOutCubic,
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
        children: [person, step],
      ),
    );
  }
}

/// Gold, silver or bronze cup with the player's picture on it and a medal
/// showing the rank.
class _Cup extends StatelessWidget {
  final int place;
  final LeaderboardEntry entry;
  final String rank;
  final double size;

  const _Cup({
    required this.place,
    required this.entry,
    required this.rank,
    required this.size,
  });

  /// Light, middle and dark shade of each metal.
  static const _metals = [
    (Color(0xFFFFE680), Color(0xFFFFB92E), Color(0xFFB86A00)),
    (Color(0xFFFFFFFF), Color(0xFFC3CDEB), Color(0xFF6C79AD)),
    (Color(0xFFFFCFA6), Color(0xFFDE8A52), Color(0xFF8E4A22)),
  ];

  @override
  Widget build(BuildContext context) {
    final metal = _metals[place];
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CupPainter(metal),
        child: Stack(
          children: [
            Positioned(
              left: size * 0.29,
              top: size * 0.13,
              child: _Avatar(entry: entry, size: size * 0.42, ring: metal.$3),
            ),
            Positioned(
              left: size * 0.02,
              top: 0,
              child: Container(
                width: size * 0.27,
                height: size * 0.27,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: metal.$2,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(color: metal.$3, offset: const Offset(0, 2)),
                  ],
                ),
                child: FittedBox(
                  child: Text(
                    rank,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      height: 1.1,
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w400,
                      color: AppTheme.ink,
                    ),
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

class _CupPainter extends CustomPainter {
  final (Color, Color, Color) metal;

  const _CupPainter(this.metal);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final (light, mid, dark) = metal;
    Rect rect(double l, double t, double r, double b) =>
        Rect.fromLTRB(w * l, w * t, w * r, w * b);
    Paint line(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * width
      ..strokeJoin = StrokeJoin.round;
    final shade = Paint()
      ..shader = LinearGradient(
        colors: [mid, light, mid, Color.lerp(mid, dark, 0.35)!],
        stops: const [0, 0.28, 0.62, 1],
      ).createShader(rect(0.18, 0, 0.82, 1));

    for (final handle in [
      rect(0.06, 0.15, 0.36, 0.50),
      rect(0.64, 0.15, 0.94, 0.50),
    ]) {
      canvas.drawOval(handle, line(dark, 0.10));
      canvas.drawOval(handle, line(mid, 0.055));
    }

    void solid(Path path) {
      canvas.drawPath(path, line(dark, 0.045));
      canvas.drawPath(path, shade);
    }

    Path box(Rect r, double radius) => Path()
      ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(w * radius)));

    solid(Path()
      ..moveTo(w * 0.44, w * 0.66)
      ..lineTo(w * 0.56, w * 0.66)
      ..lineTo(w * 0.60, w * 0.88)
      ..lineTo(w * 0.40, w * 0.88)
      ..close());
    solid(box(rect(0.28, 0.86, 0.72, 0.965), 0.035));
    solid(Path()
      ..moveTo(w * 0.20, w * 0.09)
      ..lineTo(w * 0.80, w * 0.09)
      ..cubicTo(w * 0.80, w * 0.48, w * 0.72, w * 0.70, w * 0.50, w * 0.72)
      ..cubicTo(w * 0.28, w * 0.70, w * 0.20, w * 0.48, w * 0.20, w * 0.09)
      ..close());
    solid(box(rect(0.16, 0.035, 0.84, 0.125), 0.045));
  }

  @override
  bool shouldRepaint(_CupPainter old) => old.metal != metal;
}

/// Profile photo, or the first letter of the name on a colour.
class _Avatar extends StatelessWidget {
  final LeaderboardEntry entry;
  final double size;
  final Color ring;

  /// Puts the bot tag on the picture. Without it, show a [_BotTag] nearby.
  final bool tagged;

  const _Avatar({
    required this.entry,
    required this.size,
    this.ring = Colors.white,
    this.tagged = true,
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
    final avatar = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
      child: ClipOval(
        child: ColoredBox(
          color: _fills[
              name.codeUnits.fold(0, (sum, c) => sum + c) % _fills.length],
          child: entry.isBot
              ? Icon(
                  Icons.smart_toy_rounded,
                  size: size * 0.52,
                  color: Colors.white,
                )
              : photo == null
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
    if (!entry.isBot || !tagged) return avatar;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        avatar,
        const Positioned(
          bottom: -3,
          child: _BotTag(),
        ),
      ],
    );
  }
}

/// Marks a computer rival, so nobody takes it for a person.
class _BotTag extends StatelessWidget {
  const _BotTag();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
        decoration: BoxDecoration(
          color: _navy,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: const Text(
          'ARROWBOT',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 9.5,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      );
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

  /// Space below the card.
  final double gap;

  const _EntryRow({required this.entry, this.gap = 12});

  @override
  Widget build(BuildContext context) {
    final me = entry.isMe;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: entry.spoken,
      child: Container(
        height: 60,
        margin: EdgeInsets.only(bottom: gap),
        padding: const EdgeInsets.fromLTRB(12, 0, 18, 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: me
                ? const [Color(0xFFFFE680), Color(0xFFFFC93A)]
                : const [Colors.white, Color(0xFFEFF2FF)],
          ),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: me ? const Color(0xFFC26F00) : const Color(0xFFAAB6F0),
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 28,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: me ? const Color(0xFFC26F00) : const Color(0xFF7F90FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  // Google gives no rank to private profiles.
                  entry.rank < 1 ? '–' : _grouped(entry.rank),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: 18,
                    height: 1.1,
                    fontFamily: AppTheme.displayFont,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _Avatar(entry: entry, size: 42, tagged: false),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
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
                  if (entry.isBot)
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _BotTag(),
                    ),
                ],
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
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      decoration: BoxDecoration(
        color: _navy,
        borderRadius: BorderRadius.circular(34),
      ),
      child: me != null
          ? _EntryRow(entry: me, gap: 5)
          : const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
      '${isMe ? 'you' : name}${isBot ? ', computer rival' : ''}, '
      '$score coins';
}
