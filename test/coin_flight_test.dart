import 'package:arrow_escape/services/audio/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arrow_escape/screens/home/home_screen.dart';
import 'package:arrow_escape/services/achievements/achievement_service.dart';
import 'package:arrow_escape/services/economy/economy_service.dart';
import 'package:arrow_escape/widgets/coin_flight.dart';
import 'package:arrow_escape/widgets/economy_chips.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AchievementService.setInstance(null);
    EconomyProvider.setInstance(createEconomyService(useInMemory: true));
    await EconomyProvider.instance.init();
    CoinFlight.inFlight.value = 0;
  });

  late BuildContext page;
  Future<void> pump(WidgetTester tester,
          {bool counter = true, bool still = false}) =>
      tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: Scaffold(
              body: Column(children: [
                if (counter) const CoinChip(),
                Builder(builder: (context) {
                  page = context;
                  return const SizedBox();
                }),
              ]),
            ),
          ),
        ),
      ));

  Future<void> earn(int coins) async {
    await EconomyProvider.instance.addCoins(coins);
    CoinFlight.fly(page, coins: coins, from: const Offset(200, 500));
  }

  for (final coins in [1, 5, 50]) {
    testWidgets('counter climbs to the exact total for $coins coins',
        (tester) async {
      await pump(tester);
      await earn(coins);
      await tester.pump();
      // Saved at once, shown as they land.
      expect(await EconomyProvider.instance.getCoins(), 10 + coins);
      expect(find.text('10'), findsOneWidget);
      var last = 10;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final shown = EconomyProvider.instance.coinsListenable.value -
            CoinFlight.inFlight.value;
        expect(shown, inInclusiveRange(last, 10 + coins));
        last = shown;
      }
      await tester.pumpAndSettle();
      expect(find.text('${10 + coins}'), findsOneWidget);
      expect(CoinFlight.inFlight.value, 0);
    });
  }

  testWidgets('leaving mid-flight never hides coins', (tester) async {
    await pump(tester);
    await earn(5);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(CoinFlight.inFlight.value, 0);
    await pump(tester);
    await tester.pumpAndSettle();
    expect(find.text('15'), findsOneWidget);
  });

  testWidgets('no counter, or animations off: the total shows right away',
      (tester) async {
    await pump(tester, counter: false);
    await earn(5);
    expect(CoinFlight.inFlight.value, 0);
    await pump(tester, still: true);
    await earn(5);
    await tester.pump();
    expect(find.text('20'), findsOneWidget);
    expect(CoinFlight.inFlight.value, 0);
  });

  testWidgets('daily reward coins fly to the home counter over the popup',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily Reward'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Claim 5 coins'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(CoinFlight.inFlight.value, 5);
    // The home counter plus its bright copy above the popup.
    expect(find.byType(CoinChip), findsNWidgets(2));
    await tester.pumpAndSettle();
    expect(find.byType(CoinChip), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
  });

  testWidgets('collecting coins plays the coin tune once', (tester) async {
    final played = <GameSound>[];
    AudioService.debugOnPlay = played.add;
    addTearDown(() => AudioService.debugOnPlay = null);
    late BuildContext page;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          const CoinChip(),
          Builder(builder: (context) {
            page = context;
            return const SizedBox();
          }),
        ]),
      ),
    ));
    CoinFlight.fly(page, coins: 20, from: const Offset(200, 500));
    await tester.pumpAndSettle();
    expect(played, [GameSound.coin]);
    CoinFlight.fly(page, coins: 0);
    expect(played, [GameSound.coin]);
    expect(CoinFlight.inFlight.value, 0);
  });
}
