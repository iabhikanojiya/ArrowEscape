import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arrow_escape/core/constants/app_constants.dart';
import 'package:arrow_escape/game/engine/puzzle_engine.dart';
import 'package:arrow_escape/game/levels/shape_level_generator.dart';
import 'package:arrow_escape/game/rendering/puzzle_painter.dart';
import 'package:arrow_escape/models/arrow.dart';
import 'package:arrow_escape/models/level.dart';
import 'package:arrow_escape/models/puzzle_path.dart';
import 'package:arrow_escape/screens/game/game_screen.dart';
import 'package:arrow_escape/screens/game/level_complete_screen.dart';
import 'package:arrow_escape/services/admob_service.dart';
import 'package:arrow_escape/services/economy/economy_service.dart';

/// Nobody may end up on a screen they can't continue from.

PuzzlePath _path(String id, List<List<int>> pts, ArrowDirection dir) =>
    PuzzlePath(
      id: id,
      points: [for (final p in pts) GridPoint(p[0], p[1])],
      direction: dir,
    );

/// Arrow 1 is free; arrow 2 is blocked by it.
Level _level({bool single = false}) => Level(
      levelId: 85,
      gridSize: 5,
      puzzlePaths: [
        _path('1', [[0, 2], [2, 2]], ArrowDirection.right),
        if (!single) _path('2', [[1, 0], [1, 1]], ArrowDirection.down),
      ],
    );

RenderCustomPaint _board(WidgetTester tester) => tester
    .renderObjectList<RenderCustomPaint>(find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PuzzlePainter))
    .first;

PuzzlePainter _painter(WidgetTester tester) =>
    _board(tester).painter as PuzzlePainter;

Offset _cell(WidgetTester tester, GridPoint p) {
  final box = _board(tester);
  final cell = box.size.width / _painter(tester).gridSize;
  return box.localToGlobal(Offset((p.x + 0.5) * cell, (p.y + 0.5) * cell));
}

/// Opens the game on top of a "MENU" page, like the real app.
Future<void> _open(WidgetTester tester, Level level) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (_) =>
                  GameScreen(levelNumber: level.levelId, level: level)),
        ),
        child: const Text('MENU'),
      ),
    ),
  ));
  await tester.tap(find.text('MENU'));
  await tester.pumpAndSettle();
}

Future<void> _finishSingle(WidgetTester tester) async {
  await _open(tester, _level(single: true));
  await tester.tapAt(_cell(tester, const GridPoint(1, 2)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 750));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'tip_blocked_arrow_seen': true});
    EconomyProvider.setInstance(createEconomyService(useInMemory: true));
    await EconomyProvider.instance.init();
  });
  tearDown(() => AdmobService.debugShowRewardedHandler = null);

  for (final zoomed in [false, true]) {
    testWidgets('Level 85 can be played to the end by tapping (zoomed: $zoomed)',
        (tester) async {
      final level = ShapeLevelGenerator.generate(85);
      await _open(tester, level);
      final view = tester.getRect(find.byType(InteractiveViewer));

      if (zoomed) {
        final a = await tester.startGesture(view.center - const Offset(30, 0));
        final b = await tester.startGesture(view.center + const Offset(30, 0));
        await tester.pump();
        await a.moveBy(const Offset(-70, 0));
        await b.moveBy(const Offset(70, 0));
        await tester.pump();
        await a.up();
        await b.up();
        await tester.pumpAndSettle();
      }

      final order = PuzzleEngine(boardSize: level.gridSize)..loadLevel(level);
      while (!order.isLevelComplete) {
        final next = order.validMoves().first;
        for (var i = 0;
            zoomed &&
                i < 10 &&
                !view.deflate(20).contains(_cell(tester, next.head));
            i++) {
          final by = view.center - _cell(tester, next.head);
          await tester.dragFrom(
              view.center,
              Offset(by.dx.clamp(-150, 150).toDouble(),
                  by.dy.clamp(-150, 150).toDouble()));
          await tester.pumpAndSettle();
        }
        await tester.tapAt(_cell(tester, next.head));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 750));
        await tester.pump();
        expect(
            _painter(tester).paths.firstWhere((p) => p.id == next.id).state,
            PathState.removed,
            reason: 'arrow ${next.id} must leave when tapped');
        order.beginMove(next);
        order.completeMove(next.id);
      }
      await _settle(tester);
      expect(find.text('Next Level'), findsOneWidget);
    });
  }

  testWidgets('Android back on the completion screen never leaves an empty board',
      (tester) async {
    await _finishSingle(tester);
    await _settle(tester);
    expect(find.byType(LevelCompleteScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LevelCompleteScreen), findsNothing);
    expect(find.text('MENU'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a save error still leads to the next level', (tester) async {
    SharedPreferences.setMockInitialValues({
      'tip_blocked_arrow_seen': true,
      AppConstants.storageKeyCompletedLevels: 'not json',
    });
    await _finishSingle(tester);
    await _settle(tester);
    expect(find.text('Next Level'), findsOneWidget);
  });

  testWidgets('Restart right after the last arrow keeps the player in the game',
      (tester) async {
    await _finishSingle(tester);
    await tester.tap(find.byTooltip('Restart'));
    await _settle(tester);
    expect(find.text('Next Level'), findsOneWidget);
  });

  testWidgets('leaving right after the last arrow shows no orphan screen',
      (tester) async {
    await _finishSingle(tester);
    // The screen is due 600 ms after completion; leave just before that.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(LevelCompleteScreen), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await _settle(tester);
    expect(find.byType(LevelCompleteScreen), findsNothing);
    expect(find.text('MENU'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('out of lives with no ad available', () {
    Future<void> loseAll(WidgetTester tester) async {
      AdmobService.debugShowRewardedHandler = (_) async => false;
      await _open(tester, _level());
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(_cell(tester, const GridPoint(1, 1)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
      }
      await tester.pumpAndSettle();
      expect(find.text('Out of Lives'), findsOneWidget);
      await tester.tap(find.textContaining('Watch Ad  +1'));
      await tester.pumpAndSettle();
      expect(find.text('Ad Not Available'), findsOneWidget);
    }

    testWidgets('Restart Level restarts instead of leaving the game',
        (tester) async {
      await loseAll(tester);
      await tester.tap(find.text('Restart Level'));
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsOneWidget);
      await tester.tapAt(_cell(tester, const GridPoint(1, 2)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(_painter(tester).movingPathId, '1');
      await tester.pumpAndSettle();
    });

    testWidgets('after Close, a blocked tap offers help again', (tester) async {
      await loseAll(tester);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tapAt(_cell(tester, const GridPoint(1, 1)));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Out of Lives'), findsOneWidget);
    });

    testWidgets('an ad error does not leave the loading screen up',
        (tester) async {
      await loseAll(tester);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      AdmobService.debugShowRewardedHandler =
          (_) async => throw StateError('ad sdk');
      await tester.tapAt(_cell(tester, const GridPoint(1, 1)));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Watch Ad  +1'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Loading ad...'), findsNothing);
      await tester.pumpAndSettle();
    });
  });

  for (final button in ['Close', 'Try Again']) {
    testWidgets('hint with no ad available: "$button" stays in the game',
        (tester) async {
      AdmobService.debugShowRewardedHandler = (_) async => false;
      await EconomyProvider.instance.setCoins(0);
      await _open(tester, _level());
      await tester.tap(find.byTooltip('Hint'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Watch Ad for Hint'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsOneWidget);
      expect(find.text('Ad Not Available'),
          button == 'Close' ? findsNothing : findsOneWidget);
    });
  }
}
