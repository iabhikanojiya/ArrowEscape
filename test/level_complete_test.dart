import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arrow_escape/core/route_observer.dart';
import 'package:arrow_escape/core/theme/app_theme.dart';
import 'package:arrow_escape/game/rendering/puzzle_painter.dart';
import 'package:arrow_escape/models/arrow.dart';
import 'package:arrow_escape/models/level.dart';
import 'package:arrow_escape/models/puzzle_path.dart';
import 'package:arrow_escape/models/reward_purpose.dart';
import 'package:arrow_escape/screens/game/game_screen.dart';
import 'package:arrow_escape/screens/game/level_complete_screen.dart';
import 'package:arrow_escape/screens/home/home_screen.dart';
import 'package:arrow_escape/screens/level_select/level_select_screen.dart';
import 'package:arrow_escape/services/achievements/achievement_service.dart';
import 'package:arrow_escape/services/admob_service.dart';
import 'package:arrow_escape/services/economy/economy_service.dart';
import 'package:arrow_escape/widgets/coin_flight.dart';

/// One free arrow, so a single tap wins.
Level _easy(int id) => Level(
  levelId: id,
  gridSize: 5,
  puzzlePaths: [
    PuzzlePath(
      id: '1',
      points: const [GridPoint(0, 2), GridPoint(2, 2)],
      direction: ArrowDirection.right,
    ),
  ],
);

/// The real screens and route names, with one-tap boards.
Future<void> _app(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      navigatorObservers: [appRouteObserver],
      initialRoute: '/home',
      onGenerateInitialRoutes: (_) => [
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/home'),
          builder: (_) => const HomeScreen(),
        ),
      ],
      routes: {
        '/level_select': (_) => const LevelSelectScreen(),
        '/game': (context) {
          final args =
              ModalRoute.of(context)!.settings.arguments
                  as Map<String, dynamic>;
          final id = args['levelNumber'] as int;
          return GameScreen(levelNumber: id, level: _easy(id));
        },
      },
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _play(WidgetTester tester, int level) async {
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .pushNamed('/game', arguments: {'levelNumber': level});
  await tester.pumpAndSettle();
}

Future<void> _win(WidgetTester tester, {bool settle = true}) async {
  final box = tester
      .renderObjectList<RenderCustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PuzzlePainter,
        ),
      )
      .last;
  final cell = box.size.width / 5;
  await tester.tapAt(box.localToGlobal(Offset(cell * 1.5, cell * 2.5)));
  await tester.pump();
  if (settle) {
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  } else {
    // Stops just after the screen has opened, before the coins leave.
    for (
      var i = 0;
      i < 80 && find.byType(LevelCompleteScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
  }
  expect(find.byType(LevelCompleteScreen), findsOneWidget);
}

Future<int> _coins() => EconomyProvider.instance.getCoins();

void main() {
  // The test font is far wider than the real ones and pushes buttons away.
  setUpAll(() async {
    for (final (family, file) in [
      (AppTheme.displayFont, 'LilitaOne-Regular'),
      (AppTheme.textFont, 'Fredoka-500'),
    ]) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'tip_blocked_arrow_seen': true});
    // Its queue must not wait on futures from an earlier test's fake clock.
    AchievementService.setInstance(null);
    EconomyProvider.setInstance(createEconomyService(useInMemory: true));
    await EconomyProvider.instance.init();
    await EconomyProvider.instance.setCoins(10);
  });
  tearDown(() => AdmobService.debugShowRewardedHandler = null);

  testWidgets('shows the level, coins and all four actions', (tester) async {
    await _app(tester);
    await _play(tester, 11);
    await _win(tester);
    expect(find.text('Level 11 Complete!'), findsOneWidget);
    expect(find.text('All arrows escaped in 1 move!'), findsOneWidget);
    expect(find.text('+3'), findsOneWidget);
    expect(find.text('2x Coins'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Ad')), findsWidgets);
    expect(find.text('Next Level'), findsOneWidget);
    expect(find.byTooltip('Home').last, findsOneWidget);
    expect(find.text('Levels'), findsNothing);
    expect(await _coins(), 13);
  });

  testWidgets('2x Coins pays once more after the ad, only once', (
    tester,
  ) async {
    var ads = 0;
    AdmobService.debugShowRewardedHandler = (purpose) async {
      expect(purpose, RewardPurpose.doubleCoins);
      ads++;
      return true;
    };
    await _app(tester);
    await _play(tester, 11);
    await _win(tester);
    await tester.tap(find.text('2x Coins'));
    await tester.tap(find.text('2x Coins'));
    await tester.pumpAndSettle();
    expect(find.text('+6'), findsOneWidget);
    await tester.tap(find.text('Coins doubled!'));
    await tester.pumpAndSettle();
    expect(ads, 1);
    expect(await _coins(), 16);
  });

  testWidgets('without an ad the coins stay and it can be retried', (
    tester,
  ) async {
    AdmobService.debugShowRewardedHandler = (_) async => false;
    await _app(tester);
    await _play(tester, 11);
    await _win(tester);
    await tester.tap(find.text('2x Coins'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No ad available'), findsOneWidget);
    expect(await _coins(), 13);
    AdmobService.debugShowRewardedHandler = (_) async => true;
    await tester.tap(find.text('2x Coins'));
    await tester.pumpAndSettle();
    expect(await _coins(), 16);
  });

  testWidgets('Next Level opens the next level, then Home shows progress', (
    tester,
  ) async {
    await _app(tester);
    expect(find.text('Level 1'), findsOneWidget);
    await _play(tester, 1);
    await _win(tester);
    await tester.tap(find.text('Next Level'));
    await tester.tap(find.text('Next Level'));
    await tester.pumpAndSettle();
    expect(find.byType(LevelCompleteScreen), findsNothing);
    expect(tester.widget<GameScreen>(find.byType(GameScreen)).levelNumber, 2);
    await _win(tester);
    await tester.tap(find.byTooltip('Home').last);
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsNothing);
    // Play must offer the next level, not the one just finished.
    expect(find.text('Level 3'), findsOneWidget);
  });

  testWidgets('Home works when started from the list', (tester) async {
    await _app(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pushNamed('/level_select');
    await tester.pumpAndSettle();
    await _play(tester, 5);
    await _win(tester);
    await tester.tap(find.byTooltip('Home').last);
    await tester.pumpAndSettle();
    expect(find.byType(LevelSelectScreen), findsNothing);
    expect(find.text('Level 6'), findsOneWidget);
  });

  for (final size in const [Size(320, 480), Size(360, 640), Size(800, 1200)]) {
    testWidgets('fits $size with large text', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          home: LevelCompleteScreen(
            levelNumber: 2000,
            moveCount: 251,
            stars: 3,
            coinsEarned: 3,
            onNextLevel: null,
            onHome: () {},
            onBack: () {},
            onDoubleCoins: () async => false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Next Level'), findsNothing);
      await tester.ensureVisible(find.text('2x Coins'));
      await tester.tap(find.text('2x Coins'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('coins count up, and nothing moves with animations off', (
    tester,
  ) async {
    Widget screen({required bool still}) => MaterialApp(
      key: ValueKey(still),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: LevelCompleteScreen(
            levelNumber: 7,
            moveCount: 9,
            stars: 3,
            coinsEarned: 3,
            onNextLevel: () {},
            onHome: () {},
            onBack: () {},
            onDoubleCoins: () async => true,
          ),
        ),
      ),
    );
    await tester.pumpWidget(screen(still: false));
    expect(find.text('+0'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('+3'), findsOneWidget);

    await tester.pumpWidget(screen(still: true));
    await tester.pump();
    expect(find.text('+3'), findsOneWidget);
    expect(find.text('Next Level'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('buttons can be tapped while they are still animating in', (
    tester,
  ) async {
    var next = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: LevelCompleteScreen(
          levelNumber: 7,
          moveCount: 9,
          stars: 3,
          coinsEarned: 3,
          onNextLevel: () => next++,
          onHome: () {},
          onBack: () {},
          onDoubleCoins: () async => true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('Next Level'));
    expect(next, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('a win saves its stars and shows them', (tester) async {
    await _app(tester);
    await _play(tester, 5);
    await _win(tester);
    await tester.pumpAndSettle();
    final screen = tester.widget<LevelCompleteScreen>(
      find.byType(LevelCompleteScreen),
    );
    expect(screen.stars, 3);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('level_stars'), '{"5":3}');
  });

  testWidgets('won coins fly to the counter; all buttons fit a small phone', (
    tester,
  ) async {
    await _app(tester);
    tester.view.physicalSize = const Size(320, 568);
    await _play(tester, 5);
    await _win(tester, settle: false);
    // Saved, but the counter waits for the coins to land.
    expect(await _coins(), 13);
    expect(CoinFlight.inFlight.value, 3);
    await tester.pumpAndSettle();
    expect(CoinFlight.inFlight.value, 0);
    for (final label in ['Next Level', '2x Coins']) {
      expect(tester.getRect(find.text(label)).bottom, lessThan(568));
    }
  });

  testWidgets('leaving before the coins fly shows them anyway', (tester) async {
    await _app(tester);
    await _play(tester, 5);
    await _win(tester, settle: false);
    expect(CoinFlight.inFlight.value, 3);
    await tester.tap(find.text('Next Level'));
    await tester.pumpAndSettle();
    expect(CoinFlight.inFlight.value, 0);
    expect(find.text('13'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
  });
}
