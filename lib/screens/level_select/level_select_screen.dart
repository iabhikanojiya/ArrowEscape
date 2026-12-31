import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/constants/app_constants.dart';
import '../../core/route_observer.dart';
import '../../core/theme/app_theme.dart';
import '../../services/achievements/achievement_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../services/storage/storage_service.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../widgets/game_ui.dart';
import '../../widgets/coin_flight.dart';
import '../../widgets/economy_chips.dart';
import 'achievements_view.dart';
import 'level_tile.dart';

class _Band {
  final String title;
  final int start;
  final int end;

  const _Band(this.title, this.start, this.end);
}

const List<_Band> _bands = [
  _Band('Basic Shapes', 1, 10),
  _Band('Patterns', 11, 20),
  _Band('Nature', 21, 35),
  _Band('Animals', 36, 55),
  _Band('Objects', 56, 75),
  _Band('Landmarks', 76, 95),
  _Band('Combination', 96, 200),
  _Band('Advanced Patterns', 201, 400),
  _Band('Expert', 401, 700),
  _Band('Master', 701, 900),
  _Band('Ultimate', 901, 1000),
  _Band('Master Shapes', 1001, 1100),
  _Band('Complex Patterns', 1101, 1200),
  _Band('Nature Combinations', 1201, 1300),
  _Band('Animal Combinations', 1301, 1400),
  _Band('Object Combinations', 1401, 1500),
  _Band('Landmark Combinations', 1501, 1600),
  _Band('Multi-Shape Puzzles', 1601, 1700),
  _Band('Expert Combinations', 1701, 1800),
  _Band('Master Challenges', 1801, 1900),
  _Band('Ultimate Challenges', 1901, 2000),
];

class LevelSelectScreen extends StatefulWidget {
  /// Opens on the Achievements tab instead of the levels.
  final bool showAchievements;

  const LevelSelectScreen({super.key, this.showAchievements = false});

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen> with RouteAware {
  int _unlockedLevel = 1;
  Set<int> _completedLevels = {};

  /// Completed levels per band, keyed by the band's first level.
  Map<int, int> _doneInBand = {};
  ScrollController? _scroll;
  Size _listSize = Size.zero;
  bool _isLoading = true;
  late int _tab = widget.showAchievements ? 1 : 0;
  late bool _achievementsVisited = widget.showAchievements;
  List<AchievementStatus> _achievements = const [];
  final Set<String> _claiming = {};

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) appRouteObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _scroll?.dispose();
    super.dispose();
  }

  /// Back on this screen after playing one or more levels.
  @override
  void didPopNext() => _loadProgress();

  Future<void> _loadProgress() async {
    final storage = createStorageService();
    await storage.init();
    final unlocked = await storage.getUnlockedLevel();
    final completed = await storage.getCompletedLevels();
    final achievements = await _loadAchievements();
    if (mounted) {
      final movedOn = unlocked != _unlockedLevel;
      setState(() {
        _doneInBand = {
          for (final band in _bands)
            band.start: completed
                .where((id) => id >= band.start && id <= band.end)
                .length,
        };
        _unlockedLevel = unlocked;
        _completedLevels = completed;
        _achievements = achievements;
        _isLoading = false;
      });
      if (movedOn) _showCurrentLevel();
    }
  }

  Future<List<AchievementStatus>> _loadAchievements() async {
    try {
      return await AchievementService.instance.load();
    } catch (e) {
      debugPrint('[Achievements] load failed: $e');
      return _achievements;
    }
  }

  void _selectTab(int tab) {
    if (tab == _tab) return;
    HapticService.selectionClick();
    setState(() {
      _tab = tab;
      if (tab == 1) _achievementsVisited = true;
    });
  }

  Future<void> _claim(AchievementStatus achievement, Offset? from) async {
    final id = achievement.def.id;
    if (_claiming.contains(id)) return;
    setState(() => _claiming.add(id));
    int? awarded;
    try {
      awarded = await AchievementService.instance.claim(id);
      if (awarded != null && mounted) {
        CoinFlight.fly(context, coins: awarded, from: from);
      }
    } catch (e) {
      debugPrint('[Achievements] claim failed: $e');
    }
    final achievements = await _loadAchievements();
    if (!mounted) return;
    setState(() {
      _claiming.remove(id);
      _achievements = achievements;
    });
    if (awarded == null) return;
    HapticService.success();
    AchievementToast.show(
      context,
      title: achievement.def.title,
      coins: awarded,
    );
  }

  void _openLevel(int levelId) {
    HapticService.selectionClick();
    Navigator.pushNamed(context, '/game', arguments: {'levelNumber': levelId});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: gamePageColor,
      body: SafeArea(
        child: Column(
          children: [
            GameHeader(
              title: _tab == 0 ? 'Levels' : 'Achievements',
              trailing: const CoinChip(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
              child: _TabSwitch(
                selected: _tab,
                claimableCount: _achievements
                    .where((a) => a.state == AchievementState.claimable)
                    .length,
                onSelect: _selectTab,
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : SmoothTabs(
                      index: _tab,
                      children: [
                        _buildLevelsTab(),
                        _achievementsVisited
                            ? AchievementsView(
                                achievements: _achievements,
                                claimingIds: _claiming,
                                onClaim: _claim,
                              )
                            : const SizedBox.shrink(),
                      ],
                    ),
            ),
            const BannerAdWidget(),
          ],
        ),
      ),
    );
  }

  static const _sidePadding = 20.0;
  static const _gapX = 10.0;
  static const _gapY = 12.0;
  static const _headerHeight = 62.0;

  static int _columnsFor(double width) => width >= 620 ? 7 : 5;

  static double _tileWidth(double width) {
    final columns = _columnsFor(width);
    return (width - _sidePadding * 2 - _gapX * (columns - 1)) / columns;
  }

  /// Scroll position that puts [levelId]'s row about a third down the list.
  double _offsetOf(int levelId) {
    final columns = _columnsFor(_listSize.width);
    final row = _tileWidth(_listSize.width) * LevelTile.aspect + _gapY;
    var offset = 0.0;
    for (final band in _bands) {
      offset += _headerHeight;
      if (levelId <= band.end) {
        offset += ((levelId - band.start) ~/ columns) * row;
        break;
      }
      offset += ((band.end - band.start) ~/ columns + 1) * row;
    }
    return math.max(0, offset - _listSize.height / 3);
  }

  void _showCurrentLevel() {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) return;
    final target = _offsetOf(
      _unlockedLevel,
    ).clamp(0.0, scroll.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(target);
    } else {
      scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  Widget _buildLevelsTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        _listSize = constraints.biggest;
        final width = _tileWidth(_listSize.width);
        _scroll ??= ScrollController(
          initialScrollOffset: _offsetOf(_unlockedLevel),
        );
        // Slivers build only the tiles on screen, so 2000 levels stay smooth.
        return GentleEntrance(
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              for (final band in _bands) ...[
                SliverToBoxAdapter(child: _buildHeader(band)),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: _sidePadding),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _columnsFor(_listSize.width),
                      crossAxisSpacing: _gapX,
                      mainAxisExtent: width * LevelTile.aspect + _gapY,
                    ),
                    itemCount: band.end - band.start + 1,
                    itemBuilder: (context, i) => Align(
                      alignment: Alignment.topCenter,
                      child: _buildTile(band.start + i, width),
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(_Band band) {
    final count = band.end - band.start + 1;
    final done = _doneInBand[band.start] ?? 0;
    return SizedBox(
      height: _headerHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _sidePadding + 2,
          12,
          _sidePadding,
          8,
        ),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  band.title,
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontWeight: FontWeight.w400,
                    fontSize: 22,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: done == count ? AppTheme.accent : Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '$done/$count',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: done == count ? Colors.white : AppTheme.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTile(int levelId, double width) {
    final completed = _completedLevels.contains(levelId);
    final unlocked =
        AppConstants.unlockAllLevels || completed || levelId <= _unlockedLevel;
    final state = completed
        ? LevelTileState.completed
        : levelId == _unlockedLevel
        ? LevelTileState.current
        : unlocked
        ? LevelTileState.open
        : LevelTileState.locked;
    return LevelTile(
      key: ValueKey(levelId),
      levelId: levelId,
      state: state,
      width: width,
      onTap: unlocked ? () => _openLevel(levelId) : null,
    );
  }
}

class _TabSwitch extends StatelessWidget {
  final int selected;
  final int claimableCount;
  final ValueChanged<int> onSelect;

  const _TabSwitch({
    required this.selected,
    required this.claimableCount,
    required this.onSelect,
  });

  static const _duration = Duration(milliseconds: 280);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0xFFBFC8F2), offset: Offset(0, 4)),
        ],
      ),
      child: Stack(
        children: [
          // Sliding indicator behind the labels.
          AnimatedAlign(
            duration: _duration,
            curve: Curves.easeOutBack,
            alignment: selected == 0
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: AnimatedContainer(
                duration: _duration,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: selected == 0
                        ? const [Color(0xFF6A7CF7), AppTheme.accent]
                        : const [Color(0xFF7B5CF0), Color(0xFF5B6FF5)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(color: Color(0xFF2F3DAE), offset: Offset(0, 3)),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                _segment(context, 0, 'LEVELS', Icons.grid_view_rounded),
                _segment(
                  context,
                  1,
                  'ACHIEVEMENTS',
                  Icons.emoji_events_rounded,
                  badge: claimableCount,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    int index,
    String label,
    IconData icon, {
    int badge = 0,
  }) {
    final active = index == selected;
    final color = active ? Colors.white : AppTheme.subtleText;
    Widget? badgeWidget;
    if (badge > 0) {
      badgeWidget = Container(
        constraints: const BoxConstraints(minWidth: 20),
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: AppTheme.coinGold,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        alignment: Alignment.center,
        child: Text(
          '$badge',
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
      );
      // Pulses while rewards are waiting on the other tab.
      if (!active && !MediaQuery.disableAnimationsOf(context)) {
        badgeWidget = badgeWidget
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .scaleXY(
              begin: 1,
              end: 1.18,
              duration: 650.ms,
              curve: Curves.easeInOut,
            );
      }
    }

    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: active ? 1.12 : 1,
                  duration: _duration,
                  curve: Curves.easeOutBack,
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedDefaultTextStyle(
                      duration: _duration,
                      style: TextStyle(
                        fontFamily: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                        color: color,
                      ),
                      child: Text(label, maxLines: 1),
                    ),
                  ),
                ),
                if (badgeWidget != null) ...[
                  const SizedBox(width: 6),
                  badgeWidget,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
