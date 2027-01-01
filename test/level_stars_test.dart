import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arrow_escape/core/theme/app_theme.dart';
import 'package:arrow_escape/screens/level_select/level_select_screen.dart';
import 'package:arrow_escape/screens/level_select/level_tile.dart';
import 'package:arrow_escape/services/achievements/achievement_service.dart';
import 'package:arrow_escape/services/storage/storage_service.dart';
import 'package:arrow_escape/widgets/game_star.dart';

Future<void> _openList(WidgetTester tester, {Size size = const Size(390, 800)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    home: const LevelSelectScreen(),
    onGenerateRoute: (s) => MaterialPageRoute<void>(
      builder: (_) => Text('opened ${(s.arguments as Map)['levelNumber']}'),
    ),
  ));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

LevelTile _tile(WidgetTester tester, int id) =>
    tester.widget<LevelTile>(find.byKey(ValueKey(id)));

List<bool> _earned(WidgetTester tester, int id) => tester
    .widgetList<GameStar>(find.descendant(
      of: find.byKey(ValueKey(id)),
      matching: find.byType(GameStar),
    ))
    .map((star) => star.earned)
    .toList();

void main() {
  setUp(() {
    AchievementService.setInstance(null);
    SharedPreferences.setMockInitialValues({
      'unlocked_level': 85,
      'completed_levels': jsonEncode([for (var i = 1; i < 85; i++) i]),
      'level_stars': jsonEncode({'82': 1, '84': 2}),
    });
  });

  for (final make in <String, StorageService Function()>{
    'device': () => SharedPreferencesStorage(),
    'memory': () => InMemoryStorage(),
  }.entries) {
    test('${make.key} storage keeps the best stars and resets', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = make.value();
      await storage.init();
      await storage.recordLevelStars(3, 2);
      await storage.addCompletedLevel(3);
      await storage.recordLevelStars(3, 1);
      expect(await storage.getLevelStars(), {3: 2});
      await storage.recordLevelStars(3, 3);
      expect(await storage.getLevelStars(), {3: 3});

      // Won before stars existed: a worse replay takes nothing away.
      await storage.addCompletedLevel(4);
      await storage.recordLevelStars(4, 1);
      expect(await storage.getLevelStars(), {3: 3});

      await storage.resetProgress();
      expect(await storage.getLevelStars(), isEmpty);
    });
  }

  test('unreadable star data is ignored', () async {
    SharedPreferences.setMockInitialValues({'level_stars': 'oops'});
    final storage = SharedPreferencesStorage();
    await storage.init();
    expect(await storage.getLevelStars(), isEmpty);
  });

  for (final size in const [Size(390, 800), Size(320, 560), Size(800, 1100)]) {
    testWidgets('list opens on the current level at $size', (tester) async {
      await _openList(tester, size: size);
      expect(tester.takeException(), isNull);
      final rect = tester.getRect(find.byKey(const ValueKey(85)));
      expect(rect.top, greaterThan(100));
      expect(rect.bottom, lessThan(size.height));
      expect(_tile(tester, 85).state, LevelTileState.current);
      expect(_tile(tester, 84).state, LevelTileState.completed);
      expect(_tile(tester, 86).state, LevelTileState.locked);
      // Best result on completed tiles; 81 was won before stars were saved.
      expect(_earned(tester, 84), [true, true, false]);
      expect(_earned(tester, 82), [true, false, false]);
      expect(_earned(tester, 81), [true, true, true]);
      expect(_earned(tester, 85), [false, false, false]);
      expect(_earned(tester, 86), [false, false, false]);
      // 81-85 share a row on phones, and stay big enough to tap.
      if (size.width < 620) {
        expect(tester.getRect(find.byKey(const ValueKey(81))).center.dy,
            moreOrLessEquals(rect.center.dy, epsilon: 3));
        expect(tester.getSize(find.byKey(const ValueKey(84))).width,
            greaterThanOrEqualTo(48));
      }
      // Only what is near the screen is built.
      expect(find.byType(LevelTile).evaluate().length, lessThan(120));
    });
  }

  testWidgets('locked levels do not open, the current one does', (tester) async {
    await _openList(tester);
    await tester.tap(find.byKey(const ValueKey(86)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('opened 86'), findsNothing);
    await tester.tap(find.byKey(const ValueKey(85)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('opened 85'), findsOneWidget);
  });

  test('every themed button and text names a bundled font', () {
    const fonts = {AppTheme.textFont, AppTheme.displayFont};
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      expect(fonts, contains(theme.textTheme.bodyMedium?.fontFamily));
      expect(theme.textTheme.headlineMedium?.fontFamily, AppTheme.displayFont);
      for (final style in [
        theme.elevatedButtonTheme.style,
        theme.outlinedButtonTheme.style,
      ]) {
        expect(fonts, contains(style?.textStyle?.resolve({})?.fontFamily));
      }
    }
  });
}
