import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/route_observer.dart';
import '../../core/theme/app_theme.dart';
import '../../services/haptics/haptic_service.dart';
import '../../services/storage/storage_service.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../widgets/game_ui.dart';
import '../../widgets/economy_chips.dart';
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
  const LevelSelectScreen({super.key});

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen> with RouteAware {
  int _unlockedLevel = 1;
  Set<int> _completedLevels = {};
  Map<int, int> _stars = {};

  /// Completed levels per band, keyed by the band's first level.
  Map<int, int> _doneInBand = {};
  ScrollController? _scroll;
  Size _listSize = Size.zero;
  bool _isLoading = true;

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
    final stars = await storage.getLevelStars();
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
        _stars = stars;
        _isLoading = false;
      });
      if (movedOn) _showCurrentLevel();
    }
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
            const GameHeader(title: 'Levels', trailing: CoinChip()),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : _buildLevels(),
            ),
            const BannerAdWidget(),
          ],
        ),
      ),
    );
  }

  static const _sidePadding = 20.0;
  static const _gapX = 10.0;
  static const _gapY = 8.0;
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

  Widget _buildLevels() {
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
      // Levels won before stars were saved count as full marks.
      stars: completed ? _stars[levelId] ?? StorageService.legacyStars : 0,
      width: width,
      onTap: unlocked ? () => _openLevel(levelId) : null,
    );
  }
}
