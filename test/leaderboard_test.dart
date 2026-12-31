import 'dart:async';
import 'dart:convert';

import 'package:arrow_escape/screens/leaderboard/leaderboard_screen.dart';
import 'package:arrow_escape/services/play_games_service.dart';
import 'package:arrow_escape/services/economy/economy_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:games_services/games_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

LeaderboardPage _page(int count, {int? me}) {
  final entries = [
    for (var i = 1; i <= count; i++)
      LeaderboardEntry(
          rank: i, name: 'Player $i', score: 5000 - i * 10, isMe: i == me),
  ];
  return LeaderboardPage(
    entries: entries,
    me: me == null
        ? null
        : LeaderboardEntry(
            rank: me, name: 'Player $me', score: 5000 - me * 10, isMe: true),
  );
}

LeaderboardScoreData _raw(int rank, String? id, {String? photo}) =>
    LeaderboardScoreData.fromJson({
      'rank': rank,
      'displayScore': '$rank',
      'rawScore': 100 - rank,
      'timestampMillis': 0,
      'scoreHolder': {
        'displayName': 'P$rank',
        'playerID': id,
        'iconImage': photo,
      },
    });

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    EconomyProvider.setInstance(createEconomyService());
    await EconomyProvider.instance.init();
  });

  Future<void> open(
    WidgetTester tester, {
    Future<bool> Function()? signIn,
    required Future<LeaderboardPage?> Function(LeaderboardRange) load,
  }) =>
      tester.pumpWidget(MaterialApp(
        home: LeaderboardScreen(
            signIn: signIn ?? () async => true, load: load),
      ));

  testWidgets('shows podium, rows and the player; tabs load once each',
      (tester) async {
    final asked = <LeaderboardRange>[];
    await open(tester, load: (range) async {
      asked.add(range);
      return range == LeaderboardRange.allTime
          ? _page(25, me: 180)
          : _page(2);
    });
    await tester.pumpAndSettle();
    expect(find.text('Player 1'), findsOneWidget);
    expect(find.text('4,990'), findsOneWidget);
    expect(find.text('Player 4'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('180'), findsOneWidget);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('Player 2'), findsOneWidget);
    expect(find.text('Player 4'), findsNothing);
    expect(find.textContaining('not ranked here yet'), findsOneWidget);

    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();
    expect(find.text('Player 4'), findsOneWidget);
    expect(asked, [LeaderboardRange.allTime, LeaderboardRange.today]);
  });

  testWidgets('a slow tab never shows up under another tab', (tester) async {
    final slow = Completer<LeaderboardPage?>();
    await open(tester,
        load: (range) => range == LeaderboardRange.allTime
            ? slow.future
            : Future.value(_page(1)));
    await tester.pump();
    expect(find.text('Loading scores...'), findsOneWidget);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    slow.complete(_page(9));
    await tester.pumpAndSettle();
    expect(find.text('Player 5'), findsNothing);
    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();
    expect(find.text('Player 5'), findsOneWidget);
  });

  testWidgets('declined sign-in, failure and empty list can recover',
      (tester) async {
    var signedIn = false;
    LeaderboardPage? page;
    await open(tester,
        signIn: () async => signedIn, load: (_) async => page);
    await tester.pumpAndSettle();
    expect(find.text('Join the ranking'), findsOneWidget);
    signedIn = true;
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Couldn\'t load scores'), findsOneWidget);
    page = const LeaderboardPage(entries: []);
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(find.text('No scores yet'), findsOneWidget);
  });

  testWidgets('leaving while loading is safe', (tester) async {
    final slow = Completer<LeaderboardPage?>();
    await open(tester, load: (_) => slow.future);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    slow.complete(_page(3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small phone with large text and long names',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final page in [
      LeaderboardPage(
        entries: [
          for (var i = 1; i < 9; i++)
            LeaderboardEntry(
                rank: 1000000 + i,
                name: i == 2 ? '' : 'A very long player name $i',
                score: 123456789),
        ],
        me: const LeaderboardEntry(
            rank: -1, name: 'Me', score: 123456789, isMe: true),
      ),
      null,
    ]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, load: (_) async => page);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  test('marks the player and survives missing or broken photos', () {
    final good = base64Encode(List.filled(90, 7));
    final page = PlayGamesService.leaderboardPageFrom([
      _raw(1, 'a',
          photo: '${good.substring(0, 60)}\n${good.substring(60)}\n'),
      _raw(2, 'b', photo: ''),
      _raw(3, null, photo: '%%%'),
    ], _raw(2, 'b'));
    expect([for (final e in page.entries) e.isMe], [false, true, false]);
    expect(page.me!.isMe, isTrue);
    expect(page.entries[0].photo, List.filled(90, 7));
    expect(page.entries[1].photo, isNull);
    expect(page.entries[2].photo, isNull);
  });
}
