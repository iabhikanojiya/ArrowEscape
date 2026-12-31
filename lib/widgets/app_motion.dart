import 'package:flutter/material.dart';

/// Shared motion for the whole app, so every screen, popup and button moves
/// the same way. All of it is skipped when the phone's "remove animations"
/// setting is on.

/// Shrinks its child slightly while pressed and springs back on release.
/// Only listens to the touch; the child keeps handling its own taps.
class PressScale extends StatefulWidget {
  final bool enabled;
  final Widget child;

  const PressScale({super.key, this.enabled = true, required this.child});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final pressed =
        _down && widget.enabled && !MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: pressed ? 0.94 : 1,
        duration: Duration(milliseconds: pressed ? 90 : 240),
        curve: pressed ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// [showDialog] with a soft scale-and-rise entrance.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
}) {
  final still = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrierColor ?? const Color(0xB3111735),
    transitionDuration: Duration(milliseconds: still ? 0 : 280),
    pageBuilder: (context, _, _) => SafeArea(child: Builder(builder: builder)),
    transitionBuilder: (_, animation, _, child) => FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
      child: _Curved(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
        builder: (move) => ScaleTransition(
          scale: move.drive(Tween(begin: 0.88, end: 1)),
          child: RepaintBoundary(child: child),
        ),
      ),
    ),
  );
}

/// Keeps one [CurvedAnimation] alive instead of making a new one on every
/// frame of a transition.
class _Curved extends StatefulWidget {
  final Animation<double> parent;
  final Curve curve;
  final Curve reverseCurve;
  final Widget Function(Animation<double> animation) builder;

  const _Curved({
    required this.parent,
    this.curve = Curves.easeOutCubic,
    this.reverseCurve = Curves.easeInCubic,
    required this.builder,
  });

  @override
  State<_Curved> createState() => _CurvedState();
}

class _CurvedState extends State<_Curved> {
  late CurvedAnimation _animation = _create();

  CurvedAnimation _create() => CurvedAnimation(
    parent: widget.parent,
    curve: widget.curve,
    reverseCurve: widget.reverseCurve,
  );

  @override
  void didUpdateWidget(_Curved old) {
    super.didUpdateWidget(old);
    if (old.parent != widget.parent) {
      _animation.dispose();
      _animation = _create();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_animation);
}

/// Tabs that keep their state; the newly chosen one fades and glides in from
/// its side. Hidden tabs stop animating.
class SmoothTabs extends StatefulWidget {
  final int index;
  final List<Widget> children;

  const SmoothTabs({super.key, required this.index, required this.children});

  @override
  State<SmoothTabs> createState() => _SmoothTabsState();
}

class _SmoothTabsState extends State<SmoothTabs>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  late final Animation<double> _curve = _enter.drive(
    CurveTween(curve: Curves.easeOutCubic),
  );
  double _side = 1;

  @override
  void didUpdateWidget(SmoothTabs old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _side = widget.index > old.index ? 1 : -1;
    if (!MediaQuery.disableAnimationsOf(context)) _enter.forward(from: 0);
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _curve,
    child: SlideTransition(
      position: _curve.drive(
        Tween(begin: Offset(0.08 * _side, 0), end: Offset.zero),
      ),
      child: IndexedStack(
        index: widget.index,
        children: [
          for (final (i, child) in widget.children.indexed)
            TickerMode(enabled: i == widget.index, child: child),
        ],
      ),
    ),
  );
}

/// Pages fade in while gliding up a little; the page below settles back.
class SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return _Curved(
      parent: secondaryAnimation,
      builder: (cover) => ScaleTransition(
        scale: cover.drive(Tween(begin: 1, end: 0.97)),
        child: _Curved(
          parent: animation,
          builder: (enter) => FadeTransition(
            opacity: enter,
            child: SlideTransition(
              position: enter.drive(
                Tween(begin: const Offset(0, 0.045), end: Offset.zero),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and grows its child in once, when it first appears.
class GentleEntrance extends StatelessWidget {
  final Widget child;

  const GentleEntrance({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
      ),
      child: child,
    );
  }
}

/// Turned off by the test setup: a loop that never ends would keep tests
/// waiting forever.
bool ambientMotionEnabled = true;

/// Drives a gentle endless loop. The animation runs 0 to 1 and repeats; it
/// stays at 0 when animations are off or [active] is false.
class AmbientLoop extends StatefulWidget {
  final Duration period;
  final bool active;
  final Widget Function(BuildContext context, Animation<double> loop) builder;

  const AmbientLoop({
    super.key,
    required this.period,
    this.active = true,
    required this.builder,
  });

  @override
  State<AmbientLoop> createState() => _AmbientLoopState();
}

class _AmbientLoopState extends State<AmbientLoop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  void _sync() {
    final run =
        widget.active &&
        ambientMotionEnabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (run && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!run) {
      _loop.stop();
      _loop.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AmbientLoop old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _sync();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _loop);
}
