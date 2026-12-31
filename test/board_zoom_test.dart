import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arrow_escape/game/rendering/puzzle_painter.dart';
import 'package:arrow_escape/models/arrow.dart';
import 'package:arrow_escape/models/level.dart';
import 'package:arrow_escape/models/puzzle_path.dart';
import 'package:arrow_escape/screens/game/game_screen.dart';

PuzzlePath _path(String id, List<List<int>> pts, ArrowDirection dir) {
  return PuzzlePath(
    id: id,
    points: [for (final p in pts) GridPoint(p[0], p[1])],
    direction: dir,
  );
}

Level _level() {
  return Level(
    levelId: 42,
    gridSize: 5,
    puzzlePaths: [
      _path('1', [
        [0, 2],
        [2, 2],
      ], ArrowDirection.right),
      _path('2', [
        [4, 4],
        [4, 3],
      ], ArrowDirection.up),
    ],
  );
}

double _currentScale(WidgetTester tester) {
  return tester
      .widget<InteractiveViewer>(find.byType(InteractiveViewer))
      .transformationController!
      .value
      .getMaxScaleOnAxis();
}

RenderCustomPaint _boardRenderObject(WidgetTester tester) {
  return tester.renderObjectList<RenderCustomPaint>(
    find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PuzzlePainter),
  ).first;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('pinch zoom works and keeps taps accurate',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester
        .pumpWidget(MaterialApp(home: GameScreen(levelNumber: 42, level: _level())));
    await tester.pumpAndSettle();

    expect(_currentScale(tester), 1.0);

    final box = _boardRenderObject(tester);
    final topLeft = box.localToGlobal(Offset.zero);
    final side = box.size.width;
    final center = topLeft + Offset(side / 2, side / 2);

    // Pinch outwards around the board centre.
    final g1 = await tester.startGesture(center - const Offset(30, 0));
    final g2 = await tester.startGesture(center + const Offset(30, 0));
    await tester.pump();
    await g1.moveBy(const Offset(-70, 0),
        timeStamp: const Duration(milliseconds: 120));
    await g2.moveBy(const Offset(70, 0),
        timeStamp: const Duration(milliseconds: 120));
    await tester.pump();
    await g1.up();
    await g2.up();
    await tester.pump();

    await tester.pumpAndSettle();

    final viewer =
        tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    final matrix = viewer.transformationController!.value;
    final scale = matrix.getMaxScaleOnAxis();
    expect(scale, greaterThan(1.5), reason: 'pinch should zoom in');

    // Tap where the centre of cell (1,2) on path 1 is now drawn.
    final cell = side / 5;
    final lx = 1 * cell + cell / 2;
    final ly = 2 * cell + cell / 2;
    final screenPoint = box.localToGlobal(Offset(lx, ly));

    await tester.tapAt(screenPoint);
    await tester.pump(const Duration(milliseconds: 90));

    final painter = _boardRenderObject(tester).painter as PuzzlePainter;
    expect(painter.movingPathId, '1',
        reason: 'taps must stay accurate while the canvas is zoomed');
  });

  testWidgets('restart resets zoom back to fit', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester
        .pumpWidget(MaterialApp(home: GameScreen(levelNumber: 42, level: _level())));
    await tester.pumpAndSettle();

    final box = _boardRenderObject(tester);
    final center = box.localToGlobal(Offset(box.size.width / 2, box.size.height / 2));

    final g1 = await tester.startGesture(center - const Offset(30, 0));
    final g2 = await tester.startGesture(center + const Offset(30, 0));
    await tester.pump();
    await g1.moveBy(const Offset(-70, 0),
        timeStamp: const Duration(milliseconds: 120));
    await g2.moveBy(const Offset(70, 0),
        timeStamp: const Duration(milliseconds: 120));
    await tester.pump();
    await g1.up();
    await g2.up();
    await tester.pumpAndSettle();

    final before = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    expect(before, greaterThan(1.5));

    await tester.tap(find.byTooltip('Restart'));
    await tester.pumpAndSettle();

    final after = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    expect(after, 1.0, reason: 'restart should restore fit-to-screen zoom');
  });

  Future<void> pumpGame(WidgetTester tester) async {
    await tester.pumpWidget(
        MaterialApp(home: GameScreen(levelNumber: 42, level: _level())));
    await tester.pumpAndSettle();
  }

  Future<void> pinchIn(WidgetTester tester) async {
    final center = tester.getCenter(find.byType(InteractiveViewer));
    final g1 = await tester.startGesture(center - const Offset(30, 0));
    final g2 = await tester.startGesture(center + const Offset(30, 0));
    await tester.pump();
    await g1.moveBy(const Offset(-70, 0));
    await g2.moveBy(const Offset(70, 0));
    await tester.pump();
    await g1.up();
    await g2.up();
    await tester.pumpAndSettle();
    expect(_currentScale(tester), greaterThan(1.5));
  }

  Offset cellOnScreen(WidgetTester tester, double x, double y) {
    final box = _boardRenderObject(tester);
    final cell = box.size.width / 5;
    return box.localToGlobal(Offset((x + 0.5) * cell, (y + 0.5) * cell));
  }

  String? movingId(WidgetTester tester) =>
      (_boardRenderObject(tester).painter as PuzzlePainter).movingPathId;

  for (final size in const [Size(400, 800), Size(800, 600)]) {
    testWidgets('zoomed board slides to every side at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpGame(tester);
      await pinchIn(tester);
      final view = tester.getRect(find.byType(InteractiveViewer));

      Future<Rect> drag(Offset by) async {
        for (var i = 0; i < 12; i++) {
          await tester.dragFrom(view.center, by);
          await tester.pumpAndSettle();
        }
        final box = _boardRenderObject(tester);
        return Rect.fromPoints(box.localToGlobal(Offset.zero),
            box.localToGlobal(box.size.bottomRight(Offset.zero)));
      }

      expect((await drag(const Offset(150, 0))).left,
          greaterThanOrEqualTo(view.left));
      expect((await drag(const Offset(-150, 0))).right,
          lessThanOrEqualTo(view.right));
      expect((await drag(const Offset(0, 150))).top,
          greaterThanOrEqualTo(view.top));
      expect((await drag(const Offset(0, -150))).bottom,
          lessThanOrEqualTo(view.bottom));

      // Bottom-right corner is in view: the arrow there must respond.
      await tester.tapAt(cellOnScreen(tester, 4, 4));
      await tester.pump(const Duration(milliseconds: 50));
      expect(movingId(tester), '2');
      await tester.pumpAndSettle();
    });
  }

  testWidgets('zoomed arrow outside the original board square is tappable',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpGame(tester);
    final box = _boardRenderObject(tester);
    final originalBottom =
        box.localToGlobal(box.size.bottomLeft(Offset.zero)).dy;
    await pinchIn(tester);
    final view = tester.getRect(find.byType(InteractiveViewer));
    await tester.dragFrom(view.center, const Offset(-150, 0));
    await tester.pumpAndSettle();

    final target = cellOnScreen(tester, 4, 4);
    expect(target.dy, greaterThan(originalBottom));
    expect(view.contains(target), isTrue);
    await tester.tapAt(target);
    await tester.pump(const Duration(milliseconds: 50));
    expect(movingId(tester), '2');
    await tester.pumpAndSettle();
  });

  testWidgets('tap during another escape is played, not dropped',
      (tester) async {
    await pumpGame(tester);
    await tester.tapAt(cellOnScreen(tester, 4, 4));
    await tester.pump(const Duration(milliseconds: 50));
    expect(movingId(tester), '2');

    await tester.tapAt(cellOnScreen(tester, 1, 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    await tester.pump();
    expect(movingId(tester), '1');
    // Unmount before the level-complete flow starts its delayed effects.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('blocked arrow shaking does not swallow a tap on another arrow',
      (tester) async {
    // Path 1 points right, straight at path 2's cell in the same row.
    final level = Level(levelId: 42, gridSize: 5, puzzlePaths: [
      _path('1', [
        [0, 2],
        [2, 2],
      ], ArrowDirection.right),
      _path('2', [
        [4, 3],
        [4, 2],
      ], ArrowDirection.up),
    ]);
    await tester.pumpWidget(
        MaterialApp(home: GameScreen(levelNumber: 42, level: level)));
    await tester.pumpAndSettle();
    await tester.tapAt(cellOnScreen(tester, 1, 2));
    await tester.pump(const Duration(milliseconds: 50));
    expect(movingId(tester), isNull);
    await tester.tapAt(cellOnScreen(tester, 4, 3));
    await tester.pump(const Duration(milliseconds: 50));
    expect(movingId(tester), '2');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
