import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arrow_escape/screens/home/daily_reward_dialog.dart';
import 'package:arrow_escape/screens/home/home_screen.dart';
import 'package:arrow_escape/screens/achievements/achievements_screen.dart';
import 'package:arrow_escape/screens/level_select/level_select_screen.dart';
import 'package:arrow_escape/services/achievements/achievement_service.dart';
import 'package:arrow_escape/services/daily_reward_service.dart';
import 'package:arrow_escape/services/economy/economy_service.dart';
import 'package:arrow_escape/services/storage/storage_service.dart';
import 'package:arrow_escape/widgets/app_motion.dart';

void main() {
  final service = DailyRewardService.instance;
  void at(DateTime time) => DailyRewardService.clock = () => time;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AchievementService.setInstance(null);
    EconomyProvider.setInstance(createEconomyService(useInMemory: true));
    await EconomyProvider.instance.init();
    at(DateTime(2027, 1, 1, 9));
  });
  tearDown(() {
    DailyRewardService.clock = DateTime.now;
    ambientMotionEnabled = false;
  });

  test('pays once a day, growing for a week, then starts over', () async {
    for (var i = 0; i < 9; i++) {
      at(DateTime(2027, 1, 1 + i, i.isEven ? 23 : 0, 30));
      expect((await service.load()).day, i % 7 + 1);
      expect(await service.claim(), DailyRewardService.rewards[i % 7]);
      expect(await service.claim(), isNull);
      expect((await service.load()).canClaim, isFalse);
    }
    expect(await EconomyProvider.instance.getCoins(), 10 + 81 + 11);
  });

  test('a missed day starts the run over', () async {
    await service.claim();
    at(DateTime(2027, 1, 2));
    await service.claim();
    at(DateTime(2027, 1, 4));
    final status = await service.load();
    expect((status.canClaim, status.day), (true, 1));
  });

  test('double taps pay once', () async {
    final paid = await Future.wait([for (var i = 0; i < 5; i++) service.claim()]);
    expect(paid.whereType<int>(), [5]);
    expect(await EconomyProvider.instance.getCoins(), 15);
  });

  test('time zones cannot repeat a day; a wrong date cannot lock out',
      () async {
    await service.claim();
    at(DateTime(2026, 12, 31, 23));
    expect(await service.claim(), isNull);
    at(DateTime(2026, 6, 1));
    expect((await service.load()).canClaim, isTrue);
  });

  test('resetting progress does not give the reward again', () async {
    await service.claim();
    final storage = createStorageService();
    await storage.init();
    await storage.resetProgress();
    expect(await service.claim(), isNull);
  });

  Future<void> home(WidgetTester tester,
      {Size size = const Size(390, 800), double text = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      home: const HomeScreen(),
      onGenerateRoute: (s) => MaterialPageRoute<void>(
        builder: (_) => s.name == '/level_select'
            ? const LevelSelectScreen()
            : s.name == '/achievements'
            ? const AchievementsScreen()
            : Scaffold(body: Text('at ${s.name} ${s.arguments}')),
      ),
    ));
  }

  testWidgets('claim from the home screen', (tester) async {
    await home(tester);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);
    await tester.tap(find.text('Daily Reward'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Claim 5 coins'));
    await tester.pumpAndSettle();
    expect(EconomyProvider.instance.coinsListenable.value, 15);
    expect(find.text('Come back tomorrow for 6 coins.'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(DailyRewardDialog), findsNothing);
    expect(find.byIcon(Icons.priority_high_rounded), findsNothing);
  });

  testWidgets('every home button goes where it says', (tester) async {
    await home(tester);
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    for (final (button, result) in [
      (find.text('Play'), find.text('at /game {levelNumber: 1}')),
      (find.text('How to Play'), find.text('at /how_to_play null')),
      (find.byTooltip('Settings'), find.text('at /settings null')),
      (find.text('Levels'), find.text('Basic Shapes')),
      (find.text('Achievements'), find.byType(AchievementsScreen)),
    ]) {
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(result, findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('home shows how many achievements can be claimed',
      (tester) async {
    await home(tester);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Achievements'), findsOneWidget);

    final storage = createStorageService();
    await storage.init();
    await storage.addCompletedLevel(1);
    AchievementService.setInstance(null);
    await tester.pumpWidget(const SizedBox());
    await home(tester);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Achievements, 1 ready to claim'),
        findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(800, 1280)]) {
    testWidgets('home and reward fit at $size with large text', (tester) async {
      await home(tester, size: size, text: 1.6);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Daily Reward'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('home keeps moving, and rests when animations are off',
      (tester) async {
    ambientMotionEnabled = true;
    await home(tester);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(const SizedBox());
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await home(tester);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
