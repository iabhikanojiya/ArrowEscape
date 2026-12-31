// ignore_for_file: curly_braces_in_flow_control_structures

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../game/engine/puzzle_engine.dart';
import '../../game/widgets/puzzle_board.dart';
import '../../models/level.dart';
import '../../models/puzzle_path.dart';
import '../../models/reward_purpose.dart';
import '../../repositories/generated_level_repository.dart';
import '../../services/achievements/achievement_service.dart';
import '../../services/admob_service.dart';
import '../../services/audio/audio_service.dart';
import '../../services/economy/economy_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../services/hints/hint_service.dart';
import '../../services/storage/level_progress_service.dart';
import '../../services/storage/storage_service.dart';
import '../../services/analytics_service.dart';
import '../../services/tips_service.dart';
import '../../widgets/ad_unavailable_dialog.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../widgets/blocked_tip_dialog.dart';
import '../../widgets/circle_button.dart';
import '../../widgets/coin_3d.dart';
import '../../widgets/coin_flight.dart';
import '../../widgets/economy_chips.dart';
import '../../widgets/game_background.dart';
import '../../widgets/game_ui.dart';
import '../../widgets/insufficient_coins_dialog.dart';
import '../../widgets/lives_display.dart';
import '../../widgets/out_of_lives_dialog.dart';
import 'level_complete_screen.dart';

class GameScreen extends StatefulWidget {
  final int levelNumber;
  final Level? level;

  const GameScreen({super.key, required this.levelNumber, this.level});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  PuzzleEngine? _engine;
  Level? _level;

  PuzzleEngine get _game => _engine!;
  bool _loading = true;

  int _restartToken = 0;
  String? _hintPathId;
  Timer? _hintTimer;
  bool _isShowingCompletion = false;
  bool _hasLeft = false;
  bool _isShowingOutOfLives = false;
  Timer? _outOfLivesTimer;
  Timer? _completionTimer;
  bool _blockedTipChecked = false;
  int _lives = 3;
  bool _completionRewardGranted = false;
  int _lastRewardCoins = 0;
  bool _isHintRewardLoading = false;
  bool _isHintProcessing = false;
  bool _isLifeRewardLoading = false;
  DateTime? _levelStartTime;

  final HintService _hintService = createHintService();
  final GeneratedLevelRepository _levelRepository = GeneratedLevelRepository();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.level != null) {
      _level = widget.level;
      _engine = PuzzleEngine(boardSize: _level!.gridSize)..loadLevel(_level!);
      _lives = 3;
      _restoreSavedProgress();
      _levelStartTime = DateTime.now();
      AnalyticsService.logLevelStarted(widget.levelNumber);
      AnalyticsService.setCrashlyticsContext(
        level: widget.levelNumber,
        lives: _lives,
      );
      AnalyticsService.logCrashlytics(
        'level_started level=${widget.levelNumber}',
      );
    } else {
      _loadLevel();
    }
    EconomyProvider.instance.init();
  }

  Future<void> _loadLevel() async {
    final level =
        _levelRepository.getLevelSync(widget.levelNumber) ??
        _levelRepository.getLevelSync(1)!;
    if (!mounted) return;
    setState(() {
      _level = level;
      _engine = PuzzleEngine(boardSize: level.gridSize)..loadLevel(level);
      _lives = 3;
      _completionRewardGranted = false;
      _isShowingCompletion = false;
      _isShowingOutOfLives = false;
      _levelStartTime = DateTime.now();
    });
    await _restoreSavedProgress();
    AnalyticsService.logLevelStarted(widget.levelNumber);
    final coins = await _economy.getCoins().catchError((_) => 0);
    AnalyticsService.setCrashlyticsContext(
      level: widget.levelNumber,
      lives: 3,
      coins: coins,
    );
    AnalyticsService.logCrashlytics(
      'level_started level=${widget.levelNumber}',
    );
  }

  /// Resumes a level the player left mid-way (back button, app closed or
  /// killed). Keeps the spinner up until the saved board is re-applied.
  Future<void> _restoreSavedProgress() async {
    final saved = await LevelProgressService.load(widget.levelNumber);
    if (!mounted) return;
    setState(() {
      if (saved != null && _level != null) {
        final ok = _game.restoreProgress(_level!, saved.removedPathIds);
        _lives = ok ? saved.lives : 3;
        if (!ok) unawaited(LevelProgressService.clear(widget.levelNumber));
      }
      _loading = false;
    });
  }

  /// Saves the current board + lives so the level can be resumed later.
  void _persistProgress() {
    if (_loading || _engine == null || _completionRewardGranted) return;
    if (_game.isLevelComplete) return;
    unawaited(
      LevelProgressService.save(
        widget.levelNumber,
        removedPathIds: _game.removedPathIds,
        lives: _lives,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _persistProgress();
    }
  }

  /// False once the player has left this screen, including while its exit
  /// transition still runs ([mounted] is true then, but a dialog opened at
  /// that point would be stranded on top of the previous screen).
  bool get _isOnScreen => mounted && (ModalRoute.of(context)?.isActive ?? true);

  /// Shows a rewarded ad; an ad SDK error counts as "no reward" so the
  /// loading state is always cleared.
  Future<bool> _showRewardedAd(RewardPurpose purpose) async {
    try {
      return await AdmobService.instance.showRewarded(purpose: purpose);
    } catch (_) {
      return false;
    }
  }

  void _clearHint({bool notify = true}) {
    _hintTimer?.cancel();
    _hintTimer = null;
    if (_hintPathId == null) return;
    _hintPathId = null;
    if (notify && mounted) setState(() {});
  }

  void _onBoardTap(PuzzlePath path) {
    _clearHint();
  }

  void _onBlockedTap(PuzzlePath path) {
    if (_isShowingOutOfLives || _isShowingCompletion || _isLifeRewardLoading)
      return;
    if (_engine == null) return;
    if (_game.isLevelComplete) return;
    if (_lives <= 0) {
      if (!_isShowingOutOfLives) {
        _outOfLivesTimer?.cancel();
        _outOfLivesTimer = Timer(const Duration(milliseconds: 200), () {
          if (!_isOnScreen) return;
          if (_isShowingOutOfLives || _isShowingCompletion) return;
          if (_game.isLevelComplete) return;
          if (_lives != 0) {
            return;
          }
          _showOutOfLivesDialog();
        });
      }
      return;
    }
    setState(() {
      _lives--;
    });
    _persistProgress();
    AnalyticsService.logArrowBlocked(widget.levelNumber);
    AnalyticsService.logLifeLost(widget.levelNumber);
    AnalyticsService.setCrashlyticsContext(
      level: widget.levelNumber,
      lives: _lives,
    );
    AnalyticsService.logCrashlytics(
      'arrow_blocked level=${widget.levelNumber} life_lost lives=$_lives',
    );
    if (_lives > 0) _maybeShowBlockedTip();
    if (_lives <= 0) {
      _lives = 0;
      AnalyticsService.logOutOfLives(widget.levelNumber);
      _outOfLivesTimer?.cancel();
      _outOfLivesTimer = Timer(const Duration(milliseconds: 700), () {
        if (!_isOnScreen) return;
        if (_isShowingOutOfLives || _isShowingCompletion) return;
        if (_game.isLevelComplete) return;
        if (_lives != 0) return;
        _showOutOfLivesDialog();
      });
    }
  }

  /// First blocked tap ever (per install): explain how arrows escape.
  Future<void> _maybeShowBlockedTip() async {
    if (_blockedTipChecked) return;
    _blockedTipChecked = true;
    if (!await TipsService.shouldShowBlockedTip()) return;
    // Let the red flash and shake play first.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!_isOnScreen ||
        _isShowingOutOfLives ||
        _isShowingCompletion ||
        _game.isLevelComplete) {
      _blockedTipChecked = false; // try again on a later blocked tap
      return;
    }
    await TipsService.markBlockedTipShown();
    if (!mounted || !_isOnScreen) return;
    await showAppDialog<void>(
      context: context,
      builder: (_) => const BlockedTipDialog(),
    );
  }

  void _showOutOfLivesDialog() {
    if (_isShowingOutOfLives) return;
    setState(() => _isShowingOutOfLives = true);
    showAppDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => OutOfLivesDialog(
        onWatchAd: _handleWatchAdForLife,
        onRestart: _handleRestartFromOutOfLives,
      ),
    ).then((_) {
      if (mounted) {
        setState(() => _isShowingOutOfLives = false);
      }
    });
  }

  Future<void> _handleWatchAdForLife() async {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
    _isShowingOutOfLives = false;
    _isLifeRewardLoading = true;
    if (mounted) setState(() {});
    AnalyticsService.logRewardedAdStarted('extra_life', widget.levelNumber);
    AnalyticsService.logCrashlytics(
      'rewarded_ad_started placement=extra_life level=${widget.levelNumber}',
    );
    final earned = await _showRewardedAd(RewardPurpose.extraLife);
    _isLifeRewardLoading = false;
    if (!mounted) return;
    if (mounted) setState(() {});
    if (earned) {
      AnalyticsService.logRewardedAdCompleted('extra_life', widget.levelNumber);
      AnalyticsService.logExtraLifeEarned(widget.levelNumber, 1);
      AnalyticsService.setCrashlyticsContext(
        level: widget.levelNumber,
        lives: (_lives + 1).clamp(0, 3),
      );
      AnalyticsService.logCrashlytics(
        'rewarded_ad_completed placement=extra_life level=${widget.levelNumber} extra_life_earned',
      );
      setState(() {
        _lives = (_lives + 1).clamp(0, 3);
      });
      _persistProgress();
      HapticService.success();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('You got +1 life!'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } else {
      AnalyticsService.logRewardedAdFailed('extra_life', 'no_ad_available');
      if (!context.mounted) return;
      showAppDialog(
        context: context,
        // The dialog closes itself before running its callbacks.
        builder: (_) => AdUnavailableDialog.forLives(
          onRestart: () => _restartLevel(reason: 'out_of_lives'),
        ),
      );
    }
  }

  void _handleRestartFromOutOfLives() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
    _isShowingOutOfLives = false;
    _restartLevel();
  }

  void _onMoveCompleted(bool levelJustCompleted) {
    if (!mounted) return;
    if (!levelJustCompleted) {
      AudioService.instance.play(GameSound.exit);
    }
    setState(() {});
    if (levelJustCompleted) {
      _handleLevelComplete();
    } else {
      _persistProgress();
    }
  }

  Future<void> _handleLevelComplete() async {
    if (_completionRewardGranted) return;
    _completionRewardGranted = true;
    unawaited(LevelProgressService.clear(widget.levelNumber));
    final durationSeconds = _levelStartTime != null
        ? DateTime.now().difference(_levelStartTime!).inSeconds
        : 0;
    try {
      await _saveProgress();
    } catch (e, stack) {
      // The player must still get the screen that leads to the next level.
      debugPrint('Saving level completion failed: $e\n$stack');
    }

    if (!mounted) return;
    setState(() => _isShowingCompletion = true);

    AnalyticsService.logLevelCompleted(
      widget.levelNumber,
      _game.moveCount,
      durationSeconds,
    );
    AnalyticsService.logCoinsEarned(3, 'level_completion', widget.levelNumber);
    final coinsAfter = await _economy.getCoins().catchError((_) => 0);
    AnalyticsService.setCrashlyticsContext(
      level: widget.levelNumber,
      coins: coinsAfter,
    );
    AnalyticsService.logCrashlytics(
      'level_completed level=${widget.levelNumber} moves=${_game.moveCount} duration=$durationSeconds',
    );

    HapticService.success();
    AudioService.instance.play(GameSound.levelComplete);

    _completionTimer = Timer(const Duration(milliseconds: 600), () {
      if (_isOnScreen && _isShowingCompletion) _showCompletionScreen();
    });
  }

  /// One star per heart left; winning always earns at least one.
  int get _starsEarned => _lives.clamp(1, 3);

  Future<void> _saveProgress() async {
    final storage = createStorageService();
    await storage.init();
    await _economy.init();

    await storage.recordLevelStars(widget.levelNumber, _starsEarned);
    await storage.addCompletedLevel(widget.levelNumber);

    final currentUnlocked = await storage.getUnlockedLevel();
    final nextLevelId = widget.levelNumber + 1;
    if (nextLevelId > currentUnlocked &&
        nextLevelId <= AppConstants.maxLevels) {
      await storage.setUnlockedLevel(nextLevelId);
    }

    await _economy.addCoins(3);
    // The counter shows them once they have flown in on the next screen.
    CoinFlight.hold(3);
    _heldCoins = 3;
    if (!mounted) _releaseHeldCoins();
    _lastRewardCoins = 3;
    // Unlocks First Step / world achievements right away, after the +3 so the
    // level reward never waits on it. Rewards are still claimed manually.
    unawaited(AchievementService.instance.syncUnlocks());
  }

  EconomyService get _economy => EconomyProvider.instance;

  /// Won coins the counter doesn't show yet.
  int _heldCoins = 0;

  void _releaseHeldCoins() {
    CoinFlight.releaseLater(_heldCoins);
    _heldCoins = 0;
  }

  void _showCompletionScreen() {
    // From here on the completion screen lets them fly.
    _heldCoins = 0;
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: '/level_complete'),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(
              opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
              child: child,
            ),
        pageBuilder: (_, _, _) => LevelCompleteScreen(
          levelNumber: widget.levelNumber,
          moveCount: _game.moveCount,
          stars: _starsEarned,
          coinsEarned: _lastRewardCoins,
          onNextLevel: widget.levelNumber < AppConstants.maxLevels
              ? () => _leaveCompletion(_goToNextLevel)
              : null,
          onHome: () => _leaveCompletion(_goHome),
          onBack: () => _leaveCompletion(_goToPreviousScreen),
          onDoubleCoins: _doubleCoins,
        ),
      ),
    );
  }

  /// Runs [action] once: a second quick tap must not navigate again.
  void _leaveCompletion(void Function(NavigatorState navigator) action) {
    if (_hasLeft || !mounted) return;
    _hasLeft = true;
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    action(Navigator.of(context));
  }

  /// Replaces the completion screen and this finished level together.
  void _goToNextLevel(NavigatorState navigator) {
    final thisLevel = ModalRoute.of(context);
    var passedThisLevel = false;
    navigator.pushNamedAndRemoveUntil('/game', (route) {
      if (passedThisLevel) return true;
      passedThisLevel = route == thisLevel;
      return false;
    }, arguments: {'levelNumber': widget.levelNumber + 1});
  }

  void _goHome(NavigatorState navigator) => navigator.popUntil(
    (route) => route.isFirst || route.settings.name == '/home',
  );

  void _goToPreviousScreen(NavigatorState navigator) {
    final thisLevel = ModalRoute.of(context);
    navigator.popUntil((route) => route == thisLevel);
    navigator.pop();
  }

  /// Rewarded ad on the completion screen: pays the level's coins once more.
  Future<bool> _doubleCoins() async {
    AnalyticsService.logRewardedAdStarted('double_coins', widget.levelNumber);
    final earned = await _showRewardedAd(RewardPurpose.doubleCoins);
    if (!earned) {
      AnalyticsService.logRewardedAdFailed('double_coins', 'no_reward');
      return false;
    }
    try {
      await _economy.addCoins(_lastRewardCoins);
    } catch (_) {
      return false;
    }
    AnalyticsService.logRewardedAdCompleted('double_coins', widget.levelNumber);
    AnalyticsService.logCoinsEarned(
      _lastRewardCoins,
      'double_coins',
      widget.levelNumber,
    );
    HapticService.success();
    return true;
  }

  void _restartLevel({String reason = 'manual'}) {
    // The level is won and its completion screen is about to open.
    if (_completionRewardGranted) return;
    AnalyticsService.logLevelRestarted(widget.levelNumber, reason);
    AnalyticsService.logCrashlytics(
      'level_restarted level=${widget.levelNumber} reason=$reason',
    );
    AnalyticsService.setCrashlyticsContext(level: widget.levelNumber, lives: 3);
    _levelStartTime = DateTime.now();
    if (_isShowingOutOfLives) {
      _isShowingOutOfLives = false;
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    }
    _outOfLivesTimer?.cancel();
    _outOfLivesTimer = null;
    if (_level == null) return;
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.restart);
    setState(() {
      _game.restartLevel(_level!);
      _restartToken++;
      _hintPathId = null;
      _lives = 3;
      _completionRewardGranted = false;
      _isShowingOutOfLives = false;
    });
    _persistProgress();
    _hintTimer?.cancel();
  }

  void _undoMove() {
    if (!_game.canUndo || _isShowingCompletion || _isShowingOutOfLives) return;
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    _clearHint(notify: false);
    setState(() => _game.undo());
    _persistProgress();
  }

  Future<PuzzlePath?> _findHint() async {
    return await _hintService.getPathHint(_game);
  }

  void _showHintDisplay(PuzzlePath hintPath) {
    // ignore: avoid_print
    if (!mounted) {
      return;
    }
    AudioService.instance.play(GameSound.hint);
    HapticService.selectionClick();
    setState(() {
      _hintPathId = hintPath.id;
    });

    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) _clearHint();
    });
  }

  Future<void> _handleHintRewardedFlow() async {
    if (_isHintRewardLoading || _isHintProcessing) return;
    setState(() => _isHintRewardLoading = true);
    AnalyticsService.logRewardedAdStarted('hint', widget.levelNumber);
    AnalyticsService.logCrashlytics(
      'rewarded_ad_started placement=hint level=${widget.levelNumber}',
    );
    // Resolves only after the user returns from the ad.
    final earned = await _showRewardedAd(RewardPurpose.hint);
    if (!mounted) return;
    setState(() => _isHintRewardLoading = false);
    if (earned) {
      AnalyticsService.logRewardedAdCompleted('hint', widget.levelNumber);
      AnalyticsService.setCrashlyticsContext(level: widget.levelNumber);
      // Find the hint NOW, against the current puzzle state.
      final hintPath = await _findHint();
      if (hintPath == null) {
        return;
      }
      if (!mounted) return;
      // Reward = exactly ONE free hint. Coins are NOT touched.
      _showHintDisplay(hintPath);
    } else {
      AnalyticsService.logRewardedAdFailed('hint', 'no_ad_available');
      if (!mounted) return;
      showAppDialog(
        context: context,
        // The dialog closes itself before running its callbacks.
        builder: (_) => AdUnavailableDialog.forHint(
          onTryAgain: _handleHintRewardedFlow,
          onClose: () {},
        ),
      );
    }
  }

  Future<void> _showHint() async {
    if (_isHintProcessing || _isHintRewardLoading) {
      return;
    }
    if (_hintPathId != null) {
      return;
    }
    if (_game.isAnimating ||
        _game.isLevelComplete ||
        _isShowingCompletion ||
        _isShowingOutOfLives ||
        !mounted) {
      return;
    }
    _isHintProcessing = true;
    if (mounted) setState(() {});
    try {
      final hintPath = await _findHint();
      if (hintPath == null) {
        _isHintProcessing = false;
        if (mounted) setState(() {});
        return;
      }

      await _economy.init();
      final coins = await _economy.getCoins();
      if (coins >= AppConstants.hintCostCoins) {
        final spent = await _economy.spendCoins(AppConstants.hintCostCoins);
        if (!spent) {
          _isHintProcessing = false;
          if (mounted) setState(() {});
          return;
        }
        AnalyticsService.logCoinsSpent(
          AppConstants.hintCostCoins,
          'hint',
          widget.levelNumber,
        );
        AnalyticsService.logHintUsed(widget.levelNumber, 'coins');
        final coinsAfter = await _economy.getCoins().catchError((_) => 0);
        AnalyticsService.setCrashlyticsContext(coins: coinsAfter);
        AnalyticsService.logCrashlytics(
          'hint_used method=coins level=${widget.levelNumber} coins_spent=${AppConstants.hintCostCoins} coins=$coinsAfter',
        );
        _showHintDisplay(hintPath);
        _isHintProcessing = false;
        if (mounted) setState(() {});
        return;
      }

      // Do NOT show the glow yet. The hint is found and displayed only
      // AFTER the rewarded ad confirms the reward.
      _clearHint(notify: false);
      _isHintProcessing = false;
      if (mounted) setState(() {});
      if (!mounted) return;
      if (!context.mounted) return;
      showAppDialog(
        context: context,
        builder: (context) => InsufficientCoinsDialog(
          onWatchAd: () async {
            Navigator.pop(context);
            await _handleHintRewardedFlow();
          },
          onCancel: () => Navigator.pop(context),
        ),
      );
    } catch (_) {
      _isHintProcessing = false;
      if (mounted) setState(() {});
    }
  }

  void _goBack() {
    Navigator.pop(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _persistProgress();
    _hintTimer?.cancel();
    _outOfLivesTimer?.cancel();
    _completionTimer?.cancel();
    _releaseHeldCoins();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: AppTheme.accent,
          body: Stack(
            children: [
              const Positioned.fill(child: GameBackground()),
              SafeArea(
                child: Stack(
                  children: [
                    Column(
                      children: [
                        _buildTopBar(),
                        Expanded(
                          child: _BoardCard(
                            child: _loading
                                ? const CircularProgressIndicator(
                                    strokeWidth: 2,
                                  )
                                : GentleEntrance(
                                    child: PuzzleBoard(
                                      engine: _game,
                                      restartToken: _restartToken,
                                      hintPathId: _hintPathId,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 12,
                                      ),
                                      onTapPath: _onBoardTap,
                                      onBlockedTap: _onBlockedTap,
                                      onMoveCompleted: _onMoveCompleted,
                                    ),
                                  ),
                          ),
                        ),
                        if (!_loading) ...[
                          const SizedBox(height: 10),
                          _buildMovesCaption(),
                        ],
                        _buildBottomControls(),
                        const BannerAdWidget(),
                      ],
                    ),
                    if (_isLifeRewardLoading)
                      Positioned.fill(
                        child: Container(
                          color: const Color(0xCC1B2263),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Colors.white,
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Loading ad...',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: SizedBox(
        height: 50,
        child: Stack(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    size: 44,
                    onTap: () {
                      HapticService.lightImpact();
                      AudioService.instance.play(GameSound.button);
                      _goBack();
                    },
                  ),
                  const SizedBox(width: 5),
                  CircleButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Restart',
                    size: 44,
                    onTap: _restartLevel,
                  ),
                ],
              ),
            ),
            Center(child: LivesDisplay(lives: _lives)),
            Align(alignment: Alignment.centerRight, child: const CoinChip()),
          ],
        ),
      ),
    );
  }

  Widget _buildMovesCaption() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Text.rich(
        key: ValueKey(_game.moveCount),
        TextSpan(
          text: 'LEVEL ${widget.levelNumber}',
          style: const TextStyle(
            fontSize: 16,
            fontFamily: AppTheme.displayFont,
            fontWeight: FontWeight.w400,
            letterSpacing: 0.8,
            color: Colors.white,
          ),
          children: [
            TextSpan(
              text: '   ·   ',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
            ),
            TextSpan(text: '${_game.moveCount} MOVES'),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomControls() {
    final canUndo = _game.canUndo && !_isShowingOutOfLives;
    final canHintBase =
        !_game.isAnimating &&
        !_game.isLevelComplete &&
        !_isShowingCompletion &&
        !_isShowingOutOfLives &&
        !_isHintRewardLoading &&
        !_isHintProcessing &&
        _hintPathId == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleButton(
            icon: Icons.undo_rounded,
            tooltip: 'Undo',
            size: 58,
            onTap: canUndo ? _undoMove : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: _economy.coinsListenable,
              builder: (context, coins, _) {
                final hasCoins = coins >= 10;
                final canHint = canHintBase;
                return Tooltip(
                  message: 'Hint',
                  excludeFromSemantics: true,
                  child: _isHintRewardLoading
                      ? const ChunkyTextButton(
                          label: 'Loading ad...',
                          height: 60,
                          fontSize: 16,
                          onTap: null,
                        )
                      : ChunkyTextButton(
                          label: 'Hint',
                          semanticLabel: hasCoins
                              ? 'Hint, ${AppConstants.hintCostCoins} coins'
                              : 'Hint, Watch Ad',
                          icon: Icons.lightbulb_outline_rounded,
                          height: 60,
                          onTap: canHint ? _showHint : null,
                          trailing: _HintPrice(paidWithCoins: hasCoins),
                        ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          CircleButton(
            icon: Icons.home_outlined,
            tooltip: 'Home',
            size: 58,
            onTap: () {
              HapticService.lightImpact();
              AudioService.instance.play(GameSound.button);
              _goBack();
            },
          ),
        ],
      ),
    );
  }
}

/// White board the puzzle lies on.
class _BoardCard extends StatelessWidget {
  final Widget child;

  const _BoardCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 2, 8, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(color: Color(0xFF2F3DAE), offset: Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Center(child: child),
      ),
    );
  }
}

/// What the next hint costs: coins, or an ad when there aren't enough.
class _HintPrice extends StatelessWidget {
  final bool paidWithCoins;

  const _HintPrice({required this.paidWithCoins});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (paidWithCoins)
            const Coin3D(size: 18)
          else
            const Icon(
              Icons.smart_display_rounded,
              size: 17,
              color: AppTheme.accent,
            ),
          const SizedBox(width: 4),
          Text(
            paidWithCoins ? '${AppConstants.hintCostCoins}' : 'Watch Ad',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}
