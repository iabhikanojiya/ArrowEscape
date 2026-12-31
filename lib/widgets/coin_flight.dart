import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/audio/audio_service.dart';
import '../services/haptics/haptic_service.dart';
import 'coin_3d.dart';
import 'economy_chips.dart';

/// Sends earned coins flying to the coin counter at the top of the screen.
///
/// The coins are saved before this starts; it only delays what the counter
/// *shows*, so nothing is lost if the player leaves or closes the app.
class CoinFlight {
  CoinFlight._();

  static const int _maxCoins = 12;

  /// Coins already saved but not yet shown by the counters.
  static final ValueNotifier<int> inFlight = ValueNotifier<int>(0);

  static final List<CoinChipState> _counters = [];

  static void attach(CoinChipState counter) => _counters.add(counter);
  static void detach(CoinChipState counter) => _counters.remove(counter);

  /// Keeps [coins] off the counters until [fly] is called with `held: true`,
  /// or [release].
  static void hold(int coins) => inFlight.value += coins;

  static void release(int coins) =>
      inFlight.value = math.max(0, inFlight.value - coins);

  /// [release] for use while widgets are being torn down.
  static void releaseLater(int coins) =>
      scheduleMicrotask(() => release(coins));

  /// Middle of [context]'s widget on the screen.
  static Offset? centerOf(BuildContext? context) {
    final box = context?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  /// Call right after the coins were added. They burst out of [from] and
  /// land on the newest counter one by one.
  static void fly(
    BuildContext context, {
    required int coins,
    Offset? from,
    bool held = false,
  }) {
    if (coins <= 0) return;
    if (!held) hold(coins);
    // One tune per collection; its last chord rings as the coins land.
    AudioService.instance.play(GameSound.coin);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null ||
        _counters.isEmpty ||
        MediaQuery.disableAnimationsOf(context)) {
      release(coins);
      return;
    }
    final size = MediaQuery.sizeOf(context);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _CoinFlightLayer(
        coins: coins,
        from: from ?? size.center(Offset.zero),
        onDone: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }
}

class _CoinFlightLayer extends StatefulWidget {
  final int coins;
  final Offset from;
  final VoidCallback onDone;

  const _CoinFlightLayer({
    required this.coins,
    required this.from,
    required this.onDone,
  });

  @override
  State<_CoinFlightLayer> createState() => _CoinFlightLayerState();
}

class _CoinFlightLayerState extends State<_CoinFlightLayer>
    with SingleTickerProviderStateMixin {
  static const _burstMs = 300;
  static const _flyMs = 640;
  static const _staggerMs = 60;
  static const _tailMs = 320;

  late final int _count = math.min(widget.coins, CoinFlight._maxCoins);
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: _burstMs + _flyMs + _staggerMs * (_count - 1) + _tailMs,
    ),
  );
  int _landed = 0;
  int _released = 0;
  Rect? _counter;
  bool _counterCovered = false;

  @override
  void initState() {
    super.initState();
    _findCounter();
    _time
      ..addListener(_onTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onDone();
      })
      ..forward();
  }

  @override
  void dispose() {
    _time.dispose();
    CoinFlight.releaseLater(widget.coins - _released);
    super.dispose();
  }

  /// Followed on every frame: the player may move to another screen.
  void _findCounter() {
    if (CoinFlight._counters.isEmpty) return;
    final counter = CoinFlight._counters.last;
    if (!counter.mounted) return;
    final box = counter.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    _counter = box.localToGlobal(Offset.zero) & box.size;
    _counterCovered = !(ModalRoute.of(counter.context)?.isCurrent ?? true);
  }

  void _onTick() {
    _findCounter();
    final ms = _time.value * _time.duration!.inMilliseconds;
    final landed = ((ms - _burstMs - _flyMs) / _staggerMs + 1).floor().clamp(
      0,
      _count,
    );
    if (landed <= _landed) return;
    HapticService.selectionClick();
    _landed = landed;
    final due = widget.coins * landed ~/ _count;
    CoinFlight.release(due - _released);
    _released = due;
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _time,
          builder: (_, _) {
            final counter = _counter;
            return Stack(
              children: [
                // A popup dims the counter; show a bright one on top meanwhile.
                if (counter != null && _counterCovered)
                  Positioned.fromRect(
                    rect: counter,
                    child: Opacity(
                      opacity: _fade(),
                      child: const Material(
                        type: MaterialType.transparency,
                        child: FittedBox(child: CoinChip(isTarget: false)),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _FlightPainter(
                      ms: _time.value * _time.duration!.inMilliseconds,
                      count: _count,
                      from: widget.from,
                      to: counter == null
                          ? Offset(widget.from.dx, 40)
                          : CoinChip.coinCenter(counter),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  double _fade() {
    final ms = _time.value * _time.duration!.inMilliseconds;
    final left = _time.duration!.inMilliseconds - ms;
    return math.min(ms / 160, left / 160).clamp(0.0, 1.0);
  }
}

class _FlightPainter extends CustomPainter {
  final double ms;
  final int count;
  final Offset from;
  final Offset to;

  const _FlightPainter({
    required this.ms,
    required this.count,
    required this.from,
    required this.to,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const burst = _CoinFlightLayerState._burstMs;
    const fly = _CoinFlightLayerState._flyMs;
    // The last coin is painted first, so earlier ones pass in front.
    for (var i = count - 1; i >= 0; i--) {
      // All burst out together, then leave one after another.
      final leave = burst + i * _CoinFlightLayerState._staggerMs;
      final out = Curves.easeOutBack.transform((ms / burst).clamp(0.0, 1.0));
      final t = Curves.easeInOutCubic.transform(
        ((ms - leave) / fly).clamp(0.0, 1.0),
      );
      if (t >= 1) continue;
      // Evenly spread, golden-angle spiral: looks random, never clumps.
      final around = i * 2.39996 - math.pi / 2;
      final reach = count == 1 ? 0.0 : 26 + 46 * math.sqrt((i + 1) / count);
      final spot =
          from +
          Offset(math.cos(around) * reach, math.sin(around) * reach) * out;
      double inside(double x) => x.clamp(26.0, size.width - 26);
      final start = Offset(inside(spot.dx), spot.dy);
      final bend = Offset(
        inside(start.dx + (i.isEven ? -60 : 60)),
        (start.dy + to.dy) / 2,
      );
      final p =
          start * ((1 - t) * (1 - t)) + bend * (2 * t * (1 - t)) + to * (t * t);
      final grow = (ms / burst).clamp(0.0, 1.0);
      final coin = (46 * (0.3 + 0.7 * grow)) * (1 - t) + CoinChip.coinSize * t;
      paintCoin3D(canvas, p, coin, Coin3D.restAngle + ms / 150 + i * 0.7);
    }
  }

  @override
  bool shouldRepaint(_FlightPainter old) => old.ms != ms || old.to != to;
}
