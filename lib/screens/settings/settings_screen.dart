import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../widgets/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../models/reward_purpose.dart';
import '../../services/admob_service.dart';
import '../../services/analytics_service.dart';
import '../../services/audio/audio_service.dart';
import '../../services/consent_service.dart';
import '../../services/economy/economy_service.dart';
import '../../services/haptics/haptic_service.dart';
import '../../services/settings/settings_service.dart';
import '../../services/storage/storage_service.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../widgets/chunky_button.dart';
import '../../widgets/coin_3d.dart';
import '../../widgets/coin_flight.dart';
import '../../widgets/game_ui.dart';
import '../../widgets/earn_coins_section.dart';
import '../leaderboard/leaderboard_screen.dart';
import '../../widgets/economy_chips.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final GlobalKey _earnKey = GlobalKey();
  bool _hapticsEnabled = true;
  bool _soundEnabled = true;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = createSettingsService();
    await settings.init();
    final haptics = await settings.getHapticsEnabled();
    final sound = await settings.getSoundEnabled();
    if (mounted) {
      setState(() {
        _hapticsEnabled = haptics;
        _soundEnabled = sound;
        _isLoading = false;
      });
      await HapticService.initialize(settings);
      await AudioService.instance.initialize(settings: settings);
    }
  }

  Future<void> _toggleHaptics(bool value) async {
    await HapticService.setEnabled(value);
    setState(() => _hapticsEnabled = value);
    if (value) HapticService.selectionClick();
    if (_soundEnabled) AudioService.instance.play(GameSound.button);
  }

  Future<void> _toggleSound(bool value) async {
    await AudioService.instance.setEnabled(value);
    setState(() => _soundEnabled = value);
    if (value) AudioService.instance.play(GameSound.button);
    if (value && _hapticsEnabled) HapticService.selectionClick();
  }

  void _openLeaderboard() {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/leaderboard'),
        builder: (_) => const LeaderboardScreen(),
      ),
    );
  }

  Future<void> _openPrivacyOptions() async {
    HapticService.lightImpact();
    AudioService.instance.play(GameSound.button);
    final shown = await ConsentService.instance.showPrivacyOptionsForm();
    if (shown || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      _snackbar(
        'Privacy options aren\'t available right now. Please try again.',
      ),
    );
  }

  Future<void> _resetProgress() async {
    final confirm = await _confirmDialog(
      title: 'Reset progress?',
      message:
          'All completed levels will be cleared and your coins will go back to 10. You will start again from level 1.',
      confirmLabel: 'Reset',
    );
    if (confirm && mounted) {
      final storage = createStorageService();
      final economy = EconomyProvider.instance;
      await storage.init();
      await economy.init();
      await storage.resetProgress();
      await economy.reset();
      if (mounted) {
        HapticService.mediumImpact();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(_snackbar('Progress reset · back to level 1'));
        setState(() {});
      }
    }
  }

  SnackBar _snackbar(String message) {
    return SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  Future<bool> _confirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showAppDialog<bool>(
      context: context,
      builder: (context) => GameDialog(
        picture: const ChunkyBadge(
          icon: Icons.restart_alt_rounded,
          colors: ChunkyColors.coral,
        ),
        title: title,
        message: message,
        primary: ChunkyTextButton(
          label: confirmLabel,
          colors: ChunkyColors.coral,
          onWhite: true,
          onTap: () => Navigator.pop(context, true),
        ),
        secondary: ChunkyTextButton(
          label: 'Cancel',
          colors: ChunkyColors.indigo,
          height: 56,
          fontSize: 17,
          onWhite: true,
          onTap: () => Navigator.pop(context, false),
        ),
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: gamePageColor,
      body: SafeArea(
        child: Column(
          children: [
            const GameHeader(title: 'Settings', trailing: CoinChip()),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      children: [
                        _sectionLabel('Feedback', 0),
                        _group([
                          _ToggleTile(
                            icon: Icons.volume_up_rounded,
                            colors: ChunkyColors.teal,
                            title: 'Sound',
                            subtitle: 'Clicks, whooshes and chimes',
                            value: _soundEnabled,
                            onChanged: _toggleSound,
                          ),
                          _divider(),
                          _ToggleTile(
                            icon: Icons.vibration_rounded,
                            colors: ChunkyColors.violet,
                            title: 'Haptics',
                            subtitle: 'Subtle vibration on actions',
                            value: _hapticsEnabled,
                            onChanged: _toggleHaptics,
                          ),
                        ], 0),
                        const SizedBox(height: 18),
                        _sectionLabel('Help', 1),
                        _group([
                          _ActionTile(
                            icon: Icons.school_rounded,
                            colors: ChunkyColors.gold,
                            title: 'How to play',
                            subtitle: 'Learn the rules in 30 seconds',
                            danger: false,
                            onTap: () {
                              HapticService.lightImpact();
                              AudioService.instance.play(GameSound.button);
                              Navigator.pushNamed(context, '/how_to_play');
                            },
                          ),
                          _divider(),
                          _ActionTile(
                            icon: Icons.leaderboard_rounded,
                            colors: ChunkyColors.indigo,
                            title: 'Leaderboard',
                            subtitle: 'Google Play Games · Coins Earned',
                            danger: false,
                            onTap: _openLeaderboard,
                          ),
                        ], 1),
                        const SizedBox(height: 18),
                        _sectionLabel('Earn Coins', 2),
                        EarnCoinsSection(
                              key: _earnKey,
                              onWatchAd: () async {
                                AnalyticsService.logRewardedAdStarted(
                                  'earn_coins',
                                  null,
                                );
                                AnalyticsService.logCrashlytics(
                                  'rewarded_ad_started placement=earn_coins',
                                );
                                final earned = await AdmobService.instance
                                    .showRewarded(purpose: RewardPurpose.coins);
                                if (!mounted) return;
                                if (earned) {
                                  AnalyticsService.logRewardedAdCompleted(
                                    'earn_coins',
                                    null,
                                  );
                                  final economy = EconomyProvider.instance;
                                  await economy.init();
                                  await economy.addCoins(3);
                                  if (context.mounted) {
                                    CoinFlight.fly(
                                      context,
                                      coins: 3,
                                      from: CoinFlight.centerOf(
                                        _earnKey.currentContext,
                                      ),
                                    );
                                  }
                                  AnalyticsService.logCoinsEarned(
                                    3,
                                    'rewarded_ad',
                                    null,
                                  );
                                  final coins = await economy
                                      .getCoins()
                                      .catchError((_) => 0);
                                  AnalyticsService.setCrashlyticsContext(
                                    coins: coins,
                                  );
                                  AnalyticsService.logCrashlytics(
                                    'rewarded_ad_completed placement=earn_coins coins_earned=3',
                                  );
                                  HapticService.success();
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Coin3D(size: 20),
                                          SizedBox(width: 8),
                                          Text(
                                            '+3 Coins',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  );
                                  if (mounted) setState(() {});
                                } else {
                                  AnalyticsService.logRewardedAdFailed(
                                    'earn_coins',
                                    'no_ad_available',
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: const Text(
                                        'Ad isn\'t available right now. Please try again.',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  );
                                }
                              },
                            )
                            .animate(delay: (60 * 2).ms)
                            .fadeIn(duration: 320.ms)
                            .slideY(
                              begin: 0.04,
                              end: 0,
                              curve: Curves.easeOutCubic,
                            ),
                        const SizedBox(height: 18),
                        _sectionLabel('Data', 3),
                        _group([
                          // Required by Google UMP where consent applies
                          // (EEA/UK/CH); hidden everywhere else.
                          ValueListenableBuilder<bool>(
                            valueListenable: ConsentService
                                .instance
                                .privacyOptionsRequiredListenable,
                            builder: (context, required, _) => required
                                ? Column(
                                    children: [
                                      _ActionTile(
                                        icon: Icons.privacy_tip_rounded,
                                        colors: ChunkyColors.violet,
                                        title: 'Privacy & ad choices',
                                        subtitle: 'Review or change ad consent',
                                        danger: false,
                                        onTap: _openPrivacyOptions,
                                      ),
                                      _divider(),
                                    ],
                                  )
                                : const SizedBox.shrink(),
                          ),
                          _ActionTile(
                            icon: Icons.restart_alt_rounded,
                            colors: ChunkyColors.coral,
                            title: 'Reset progress',
                            subtitle: 'Back to level 1 · coins reset to 10',
                            danger: true,
                            onTap: _resetProgress,
                          ),
                        ], 3),
                        const SizedBox(height: 18),
                        _sectionLabel('About', 4),
                        _group([
                          const _InfoTile(label: 'Game', value: 'Arrow Escape'),
                          _divider(),
                          const _VersionTile(),
                        ], 4),
                        const SizedBox(height: 36),
                        Center(
                          child: Text(
                            'Thanks for playing Arrow Escape',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.subtleText.withValues(alpha: 0.7),
                            ),
                          ),
                        ).animate(delay: 250.ms).fadeIn(duration: 400.ms),
                      ],
                    ),
            ),
            const BannerAdWidget(),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text, int index) {
    return Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 9),
          child: Text(
            text.toUpperCase(),
            style: const TextStyle(
              fontSize: 15,
              fontFamily: AppTheme.displayFont,
              fontWeight: FontWeight.w400,
              letterSpacing: 0.6,
              color: Color(0xFF4A56A8),
            ),
          ),
        )
        .animate(delay: (60 * index).ms)
        .fadeIn(duration: 300.ms)
        .slideY(begin: 0.15, end: 0, curve: Curves.easeOut);
  }

  Widget _group(List<Widget> children, int index) {
    return ChunkyCard(child: Column(children: children))
        .animate(delay: (60 * index).ms)
        .fadeIn(duration: 320.ms)
        .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic);
  }

  static Widget _divider() {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 66,
      color: const Color(0xFFF1F2F9),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final ChunkyColors colors;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleTile({
    required this.icon,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            ChunkyIcon(icon: icon, colors: colors),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.subtleText,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: const Color(0xFF17AE9B),
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFFB4BCDD),
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final ChunkyColors colors;
  final String title;
  final String subtitle;
  final bool danger;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.danger,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppTheme.danger : AppTheme.ink;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            ChunkyIcon(icon: icon, colors: colors),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.subtleText,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: AppTheme.dotLavender,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the app version exactly as written in pubspec.yaml
/// (`version: 1.0.2+4`). pubspec.yaml is bundled as an asset, so the value
/// follows every change to it (on any rebuild or hot restart); the
/// installed app's version is the fallback.
class _VersionTile extends StatefulWidget {
  const _VersionTile();

  @override
  State<_VersionTile> createState() => _VersionTileState();
}

class _VersionTileState extends State<_VersionTile> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var version = await _fromPubspec();
    if (version.isEmpty) version = await _fromInstalledApp();
    if (mounted) setState(() => _version = version.isEmpty ? '–' : version);
  }

  static Future<String> _fromPubspec() async {
    try {
      final text = await rootBundle.loadString('pubspec.yaml');
      final match = RegExp(
        r'^version:\s*([^\s#]+)',
        multiLine: true,
      ).firstMatch(text);
      return match?.group(1) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<String> _fromInstalledApp() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.buildNumber.isEmpty
          ? info.version
          : '${info.version}+${info.buildNumber}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) =>
      _InfoTile(label: 'Version', value: _version);
}

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;

  const _InfoTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.subtleText,
            ),
          ),
        ],
      ),
    );
  }
}
