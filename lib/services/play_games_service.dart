import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:games_services/games_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'economy/economy_service.dart';
import 'leaderboard_rivals.dart';

/// Time span of a leaderboard.
enum LeaderboardRange { today, week, allTime }

/// One player on the leaderboard.
class LeaderboardEntry {
  /// Below 1 when Google gives no rank (e.g. a private profile).
  final int rank;
  final String name;
  final int score;
  final Uint8List? photo;
  final bool isMe;

  /// A computer rival, not a person. Must be marked as such on screen.
  final bool isBot;

  const LeaderboardEntry({
    required this.rank,
    required this.name,
    required this.score,
    this.photo,
    this.isMe = false,
    this.isBot = false,
  });

  LeaderboardEntry withRank(int rank) => LeaderboardEntry(
        rank: rank,
        name: name,
        score: score,
        photo: photo,
        isMe: isMe,
        isBot: isBot,
      );
}

class LeaderboardPage {
  /// Best first.
  final List<LeaderboardEntry> entries;

  /// The signed-in player; null without a score in this time span.
  final LeaderboardEntry? me;

  const LeaderboardPage({required this.entries, this.me});
}

/// Google Play Games Services v2 (Android only), via `games_services`.
///
/// All Play Games calls in the app go through here. Every method is
/// best-effort: failures, timeouts and missing Play Games are swallowed so
/// the game keeps working when the player isn't signed in.
class PlayGamesService {
  PlayGamesService._();
  static final PlayGamesService instance = PlayGamesService._();

  /// "Coins Earned" leaderboard ID from Play Console
  /// (Play Games Services > Leaderboards).
  static const String coinsEarnedLeaderboardId = 'CgkIr4bigc8GEAIQAQ';

  static const String _lastSubmittedKey = 'play_games_last_submitted_coins';

  // The plugin never answers if no Activity is attached, so every call is
  // bounded to avoid hanging futures.
  static const Duration _authTimeout = Duration(seconds: 15);
  static const Duration _callTimeout = Duration(seconds: 10);
  // Includes every player's photo, fetched one after another.
  static const Duration _scoresTimeout = Duration(seconds: 30);
  // The interactive sign-in sheet waits on the player.
  static const Duration _interactiveTimeout = Duration(minutes: 2);

  bool _isSignedIn = false;
  Future<bool>? _initFuture;
  // Serialises submissions so rapid coin changes can't race each other.
  Future<void> _submitQueue = Future<void>.value();

  bool get isSignedIn => _isSignedIn;

  bool get _isSupported => !kIsWeb && Platform.isAndroid;

  /// Picks up the silent sign-in Play Games v2 performs on launch and starts
  /// following the coin balance. Never shows UI. Safe to call more than once.
  Future<bool> initialize() => _initFuture ??= _initialize();

  Future<bool> _initialize() async {
    if (!_isSupported) return false;
    // Every coin change in the game goes through the economy's notifier, so
    // this catches all earning flows without touching coin logic.
    final coins = EconomyProvider.instance.coinsListenable;
    coins.addListener(() => submitCoinsEarned(coins.value));
    try {
      _isSignedIn = await GameAuth.isSignedIn.timeout(_authTimeout);
    } catch (e) {
      _log('auth check failed: $e');
      _isSignedIn = false;
    }
    if (_isSignedIn) unawaited(_submitCurrentCoins());
    return _isSignedIn;
  }

  /// Interactive sign-in. Call only from a player action (e.g. a button).
  Future<bool> signIn() async {
    if (!_isSupported) return false;
    if (_isSignedIn) return true;
    try {
      await GameAuth.signIn().timeout(_interactiveTimeout);
      _isSignedIn = true;
    } catch (e) {
      _log('sign-in failed: $e');
      _isSignedIn = false;
    }
    if (_isSignedIn) unawaited(_submitCurrentCoins());
    return _isSignedIn;
  }

  /// Submits the player's coin total to the "Coins Earned" leaderboard if it
  /// is higher than the last total submitted from this device.
  Future<void> submitCoinsEarned(int coins) =>
      _submitQueue = _submitQueue.then((_) => _submitCoins(coins));

  Future<void> _submitCoins(int coins) async {
    if (!_isSupported || !_isSignedIn || coins <= 0) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSubmitted = prefs.getInt(_lastSubmittedKey) ?? 0;
      if (coins <= lastSubmitted) return;
      await Leaderboards.submitScore(
        score: Score(
          androidLeaderboardID: coinsEarnedLeaderboardId,
          value: coins,
        ),
      ).timeout(_callTimeout);
      await prefs.setInt(_lastSubmittedKey, coins);
    } catch (e) {
      _log('score submit failed: $e');
    }
  }

  /// Best 25 players and the player's own place, joined by computer rivals
  /// while there are few real players. Null if it couldn't load.
  Future<LeaderboardPage?> loadLeaderboard(LeaderboardRange range) async {
    if (!_isSupported || !_isSignedIn) return null;
    final timeScope = switch (range) {
      LeaderboardRange.today => TimeScope.today,
      LeaderboardRange.week => TimeScope.week,
      LeaderboardRange.allTime => TimeScope.allTime,
    };
    try {
      // Let a score that is on its way arrive first.
      await _submitQueue;
      final (scores, mine) = await (
        Leaderboards.loadLeaderboardScores(
          androidLeaderboardID: coinsEarnedLeaderboardId,
          scope: PlayerScope.global,
          timeScope: timeScope,
          forceRefresh: true,
          maxResults: 25,
        ).timeout(_scoresTimeout),
        _loadMyScore(timeScope),
      ).wait;
      if (scores == null) return null;
      return LeaderboardRivals.blend(
        leaderboardPageFrom(scores, mine),
        range,
        DateTime.now(),
      );
    } catch (e) {
      _log('loading scores failed: $e');
      return null;
    }
  }

  /// Null when the player has no score in this time span.
  Future<LeaderboardScoreData?> _loadMyScore(TimeScope timeScope) async {
    try {
      return await Leaderboards.getPlayerScoreObject(
        androidLeaderboardID: coinsEarnedLeaderboardId,
        scope: PlayerScope.global,
        timeScope: timeScope,
      ).timeout(_callTimeout);
    } catch (e) {
      _log('own score unavailable: $e');
      return null;
    }
  }

  @visibleForTesting
  static LeaderboardPage leaderboardPageFrom(
    List<LeaderboardScoreData> scores,
    LeaderboardScoreData? mine,
  ) {
    bool isMine(LeaderboardScoreData s) {
      if (mine == null) return false;
      final id = s.scoreHolder.playerID, myId = mine.scoreHolder.playerID;
      if (id != null && myId != null) return id == myId;
      return s.rank == mine.rank &&
          s.scoreHolder.displayName == mine.scoreHolder.displayName;
    }

    LeaderboardEntry entry(LeaderboardScoreData s, bool isMe) =>
        LeaderboardEntry(
          rank: s.rank,
          name: s.scoreHolder.displayName,
          score: s.rawScore,
          photo: _decodePhoto(s.scoreHolder.iconImage),
          isMe: isMe,
        );

    return LeaderboardPage(
      entries: [for (final s in scores) entry(s, isMine(s))],
      me: mine == null ? null : entry(mine, true),
    );
  }

  /// Android sends photos as base64 with line breaks, or an empty string.
  static Uint8List? _decodePhoto(String? data) {
    final clean = data?.replaceAll(RegExp(r'\s'), '') ?? '';
    if (clean.isEmpty) return null;
    try {
      return base64Decode(clean);
    } on FormatException {
      return null;
    }
  }

  /// Opens the Play Games leaderboard UI, signing in first if needed.
  /// Returns false if Play Games is unavailable or the player declined.
  Future<bool> showLeaderboards() async {
    if (!_isSupported) return false;
    if (!await signIn()) return false;
    try {
      await Leaderboards.showLeaderboards(
        androidLeaderboardID: coinsEarnedLeaderboardId,
      ).timeout(_callTimeout);
      return true;
    } catch (e) {
      _log('show leaderboards failed: $e');
      return false;
    }
  }

  /// Catches the leaderboard up with coins earned while signed out
  /// (or before Play Games was added).
  Future<void> _submitCurrentCoins() async {
    try {
      await submitCoinsEarned(await EconomyProvider.instance.getCoins());
    } catch (e) {
      _log('coin balance sync failed: $e');
    }
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('[PlayGames] $message');
  }
}
