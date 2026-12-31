import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/puzzle_path.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../engine/puzzle_engine.dart';
import '../rendering/path_geometry.dart';
import '../rendering/puzzle_painter.dart';

class PuzzleBoard extends StatefulWidget {
  final PuzzleEngine engine;
  final int restartToken;
  final String? hintPathId;

  /// Space kept around the board at 1x zoom. It is still part of the touch
  /// area, so a zoomed board can be dragged and tapped there too.
  final EdgeInsets padding;
  final void Function(PuzzlePath path)? onTapPath;
  final void Function(PuzzlePath path)? onBlockedTap;
  final ValueChanged<bool>? onMoveCompleted;

  const PuzzleBoard({
    super.key,
    required this.engine,
    this.restartToken = 0,
    this.hintPathId,
    this.padding = EdgeInsets.zero,
    this.onTapPath,
    this.onMoveCompleted,
    this.onBlockedTap,
  });

  @override
  State<PuzzleBoard> createState() => _PuzzleBoardState();
}

class _PuzzleBoardState extends State<PuzzleBoard>
    with TickerProviderStateMixin {
  static const double _minScale = 0.85;
  static const double _maxScale = 2.8;

  late final AnimationController _moveController;
  late final AnimationController _shakeController;
  late final AnimationController _hintController;
  final TransformationController _transform = TransformationController();

  Timer? _blockedTimer;
  String? _blockedPathId;
  double _side = 0;

  /// Top-left of the board inside the (larger) touch area, at 1x zoom.
  Offset _boardOrigin = Offset.zero;

  /// Arrows tapped while another one was still escaping, in tap order.
  final List<String> _queuedTaps = [];

  final Map<String, TracedPath> _shapeCache = {};
  TracedPath? _activeTrace;
  double _moveBodyLength = 0;

  @override
  void initState() {
    super.initState();
    _moveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addStatusListener(_onMoveStatus);
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _hintController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  void _onMoveStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final id = widget.engine.animatingPathId;
    if (id == null) return;
    final levelCompleted = widget.engine.completeMove(id);
    _shapeCache.removeWhere((key, _) => key.startsWith('$id|'));
    if (mounted) setState(() => _activeTrace = null);
    widget.onMoveCompleted?.call(levelCompleted);
    _playQueuedTaps();
  }

  /// Plays taps made during the previous escape. Stops at the first arrow
  /// that starts moving (the rest follow it) and drops the remainder after a
  /// blocked arrow, so one burst of taps never costs several lives.
  void _playQueuedTaps() {
    while (mounted && _queuedTaps.isNotEmpty) {
      if (widget.engine.isLevelComplete) {
        _queuedTaps.clear();
        return;
      }
      final path = widget.engine.getPathById(_queuedTaps.removeAt(0));
      if (path == null || path.state != PathState.active) continue;
      if (!_playPath(path)) _queuedTaps.clear();
      if (widget.engine.isAnimating) {
        if (_queuedTaps.isNotEmpty) _hurryMove();
        return;
      }
    }
  }

  /// Finishes the current escape quickly because another tap is waiting.
  void _hurryMove() {
    const quick = Duration(milliseconds: 120);
    final remaining = _moveController.duration! * (1 - _moveController.value);
    if (remaining > quick) _moveController.animateTo(1, duration: quick);
  }

  @override
  void didUpdateWidget(covariant PuzzleBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.restartToken != oldWidget.restartToken) {
      _resetAnimations();
    }
    if (widget.hintPathId != null &&
        widget.hintPathId != oldWidget.hintPathId) {
      _hintController.repeat();
    } else if (widget.hintPathId == null && _hintController.isAnimating) {
      _hintController.stop();
      _hintController.value = 0;
    }
  }

  void _resetAnimations() {
    _queuedTaps.clear();
    _moveController.reset();
    _shakeController.reset();
    _hintController.stop();
    _hintController.value = 0;
    _blockedTimer?.cancel();
    _blockedTimer = null;
    _blockedPathId = null;
    _transform.value = Matrix4.identity();
    _shapeCache.clear();
    _activeTrace = null;
  }

  @override
  void dispose() {
    _blockedTimer?.cancel();
    _transform.dispose();
    _moveController.dispose();
    _shakeController.dispose();
    _hintController.dispose();
    super.dispose();
  }

  void _handleTapUp(TapUpDetails details) {
    final engine = widget.engine;
    if (engine.isLevelComplete || !engine.hasPaths || _side <= 0) return;

    // The detector sits inside the InteractiveViewer, so localPosition is
    // already in unzoomed scene coordinates.
    final path = _hitTest(details.localPosition - _boardOrigin, _side);
    if (path == null) return;

    if (engine.isAnimating) {
      if (!_queuedTaps.contains(path.id)) _queuedTaps.add(path.id);
      _hurryMove();
      return;
    }
    // A repeated tap on the arrow that is already shaking costs nothing.
    if (_shakeController.isAnimating && path.id == _blockedPathId) return;

    _playPath(path);
  }

  /// Escapes [path], or shakes it and returns false when it is blocked.
  bool _playPath(PuzzlePath path) {
    final engine = widget.engine;
    widget.onTapPath?.call(path);

    if (engine.canPathMove(path)) {
      HapticService.selectionClick();
      AudioService.instance.play(GameSound.move);
      if (engine.beginMove(path)) {
        final cell = PathGeometry.cellSizeFor(_side, engine.boardSize);
        final stroke = (cell * 0.20).clamp(7.0, 12.0).toDouble();
        // Slither escape: the body flows through its own bends, then out
        // along the arrowhead direction (the canonical escape direction).
        final cornerRadius = PathGeometry.cornerRadiusFor(cell);
        _moveBodyLength = PathGeometry.buildTracedPath(path, cell,
                roundedCorners: true, cornerRadius: cornerRadius)
            .length;
        _activeTrace = PathGeometry.buildTracedPath(
          path,
          cell,
          exitExtension: PathGeometry.slitherRunway(
              path, cell, _side, stroke * 4, _moveBodyLength),
          roundedCorners: true,
          cornerRadius: cornerRadius,
        );
        _moveController.duration = PathGeometry.escapeDuration(
            _activeTrace!.length - _moveBodyLength, cell);
        setState(() {});
        _moveController.forward(from: 0);
      }
      return true;
    } else {
      HapticService.lightImpact();
      AudioService.instance.play(GameSound.blocked);
      widget.onBlockedTap?.call(path);
      setState(() => _blockedPathId = path.id);
      _shakeController.forward(from: 0).whenCompleteOrCancel(() {
        if (!mounted || _blockedPathId != path.id) return;
        _blockedTimer?.cancel();
        _blockedTimer = Timer(const Duration(milliseconds: 350), () {
          if (mounted && _blockedPathId == path.id) {
            setState(() => _blockedPathId = null);
          }
        });
      });
      return false;
    }
  }

  PuzzlePath? _hitTest(Offset local, double side) {
    final engine = widget.engine;
    final cell = PathGeometry.cellSizeFor(side, engine.boardSize);
    // At least the arrow's own cells; the nearest arrow always wins.
    final tolerance = math.max(16.0, cell * 0.55);

    PuzzlePath? best;
    var bestDistance = tolerance;
    for (final path in engine.activePaths) {
      double d;
      if (path.points.length <= 1) {
        final center =
            PathGeometry.toPixel(path.head, cell, Offset.zero);
        d = (local - center).distance - cell * 0.3;
      } else {
        final vertices = path.points
            .map((pt) => PathGeometry.toPixel(pt, cell, Offset.zero))
            .toList();
        d = PathGeometry.distanceToPolyline(local, vertices);
      }
      if (d < bestDistance) {
        bestDistance = d;
        best = path;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;

    return AnimatedBuilder(
      animation: Listenable.merge(
          [_moveController, _shakeController, _hintController]),
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 320.0;
            final height = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : 320.0;
            final side = math.max(
              0.0,
              math.min(width - widget.padding.horizontal,
                  height - widget.padding.vertical),
            );
            _side = side;
            _boardOrigin = Offset((width - side) / 2, (height - side) / 2);
            // InteractiveViewer keeps the view within this margin of the
            // board area at every zoom level, so all edges stay reachable.
            final panMargin = side * 0.22;
            return SizedBox(
              width: width,
              height: height,
              child: InteractiveViewer(
                transformationController: _transform,
                minScale: _minScale,
                maxScale: _maxScale,
                boundaryMargin: EdgeInsets.all(panMargin),
                // Zoomed arrows must not cover the controls around the board.
                clipBehavior: Clip.hardEdge,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: _handleTapUp,
                  child: Center(
                    child: CustomPaint(
                      size: Size.square(side),
                      painter: PuzzlePainter(
                        paths: engine.paths,
                        gridSize: engine.boardSize,
                        movingPathId: engine.animatingPathId,
                        moveProgress: _moveController.value,
                        activeTrace: _activeTrace,
                        moveBodyLength: _moveBodyLength,
                        blockedPathId: _blockedPathId,
                        shakeProgress: _shakeController.value,
                        hintPathId: widget.hintPathId,
                        hintPhase: _hintController.value,
                        showDotGrid: true,
                        shapeCache: _shapeCache,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
