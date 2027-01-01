import 'dart:math' as math;

import 'play_games_service.dart';

/// Computer rivals that fill the leaderboard while the game has few players.
/// They are always marked as bots on screen, exist only on this device, and
/// step aside once [realPlayersNeeded] real players are ranked.
class LeaderboardRivals {
  LeaderboardRivals._();

  /// A full page from Google: enough real players to compete with.
  static const int realPlayersNeeded = 25;

  static const List<String> names = [
    'Captain Arrow', 'Zigzag Zoe', 'Turbo Tip', 'Maze Muncher', //
    'Sir Swoosh', 'Loopy Lou', 'Dash Bolt', 'Corner Cat',
    'Professor Path', 'Twisty Tina', 'Rocket Rex', 'Lady Lane',
    'Pixel Pete', 'Snake Charmer', 'Whirly Wolf', 'Exit Expert',
    'Bouncy Ben', 'Arrow Ace', 'Puzzle Panda', 'Tangle Tiger',
    'Speedy Spin', 'Curly Cube', 'Doctor Dodge', 'Nova Nudge',
    'Jumpy Jack', 'Grid Goblin', 'Slide Sally', 'Mighty Mole',
    'Untangle Uma', 'Flash Fox', 'Quirky Quill', 'Lucky Left',
    'Right Ronnie', 'Upward Otto', 'Downhill Dot', 'Breezy Bee',
    'Knotty Nick', 'Starry Stan', 'Comet Coco', 'Wiggle Worm',
    'Hero Hatch', 'Gizmo Gus', 'Ninja Notch', 'Pirate Pointer',
    'Queen Quiver', 'Bullseye Bo', 'Feather Finn', 'Target Tess',
    'Archer Andy', 'Ziggy Zap', 'Happy Hopper', 'Clever Clive',
    'Mystic Mo', 'Sunny Swerve', 'Rusty Robot', 'Tiny Titan',
    'Wandering Wes', 'Detour Dan', 'Shortcut Sue', 'Rookie Ray',
  ];

  /// Typical coins of the best rival. The rest step down evenly, so the next
  /// one to overtake is always close.
  static const Map<LeaderboardRange, int> _best = {
    LeaderboardRange.today: 300,
    LeaderboardRange.week: 900,
    LeaderboardRange.allTime: 2500,
  };
  static const int _lowest = 12;

  /// Rivals "play" too: their coins depend only on the time, so they rise
  /// through the day without any server and never jump when reopened.
  ///
  /// Today and this week start low and climb to a target. All time, each one
  /// climbs for a few weeks and then starts a fresh run, so the board stays
  /// lively but never runs away from real players.
  static List<LeaderboardEntry> forRange(LeaderboardRange range, DateTime now) {
    final day = DateTime.utc(now.year, now.month, now.day)
            .millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    // Days since 1970 with the time of day, on the player's own clock.
    final time =
        day + (now.hour * 60 + now.minute) / Duration.minutesPerDay;
    // Day 0 was a Thursday; weeks start on Monday.
    final week = (day + 3) ~/ 7;
    final weekStart = week * 7 - 3;
    // A new line-up every day and every week.
    final random = math.Random(switch (range) {
      LeaderboardRange.today => day,
      LeaderboardRange.week => 100000 + week,
      LeaderboardRange.allTime => 1,
    });
    final order = [...names]..shuffle(random);
    final best = _best[range]!;

    final rivals = <LeaderboardEntry>[];
    for (final (i, name) in order.indexed) {
      final target =
          best * math.pow(_lowest / best, i / (order.length - 1)).toDouble();
      final a = random.nextDouble(), b = random.nextDouble();
      final double coins;
      switch (range) {
        case LeaderboardRange.today:
          // Starts playing between midnight and 2 pm, for 4 to 9 hours.
          final done = _progress(time - day, a * 14 / 24, (4 + b * 5) / 24);
          coins = target * (0.25 + 0.75 * done);
        case LeaderboardRange.week:
          final done = _progress(time - weekStart, a * 3, 2.5 + b * 1.5);
          coins = target * (0.2 + 0.8 * done);
        case LeaderboardRange.allTime:
          final run = 20 + b * 25;
          final done = (time / run + a) % 1;
          coins = target * (0.85 + 0.35 * done) + 24 * done;
      }
      // Levels pay 3 coins each, so scores move in steps of 3.
      final score = math.max(3, coins ~/ 3 * 3 + i % 3);
      rivals.add(
        LeaderboardEntry(rank: 0, name: name, score: score, isBot: true),
      );
    }
    rivals.sort((a, b) => b.score - a.score);
    return [for (final (i, r) in rivals.indexed) r.withRank(i + 1)];
  }

  static double _progress(double time, double start, double length) =>
      ((time - start) / length).clamp(0.0, 1.0);

  /// Ranks rivals and real players together by score.
  static LeaderboardPage blend(
    LeaderboardPage page,
    LeaderboardRange range,
    DateTime now,
  ) {
    if (page.entries.length >= realPlayersNeeded) return page;
    final me = page.me;
    final everyone = [
      ...page.entries,
      // Google leaves private profiles out of the list.
      if (me != null && !page.entries.any((e) => e.isMe)) me,
      ...forRange(range, now),
    ]..sort((a, b) {
        if (a.score != b.score) return b.score - a.score;
        // Real players win ties, in Google's order.
        if (a.isBot != b.isBot) return a.isBot ? 1 : -1;
        return a.rank - b.rank;
      });
    final ranked = [
      for (final (i, e) in everyone.indexed) e.withRank(i + 1),
    ];
    return LeaderboardPage(
      entries: ranked,
      me: me == null ? null : ranked.firstWhere((e) => e.isMe),
    );
  }
}
