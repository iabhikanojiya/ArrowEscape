import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';

import '../widgets/app_motion.dart';
import '../widgets/update_ready_dialog.dart';

/// The Google Play calls, replaceable in tests.
class PlayUpdates {
  const PlayUpdates();

  /// In-app updates only exist for Android builds installed from Play.
  bool get supported => !kIsWeb && !kDebugMode && Platform.isAndroid;

  Future<AppUpdateInfo> check() => InAppUpdate.checkForUpdate();

  /// Completes once downloaded, declined or failed.
  Future<AppUpdateResult> startFlexible() => InAppUpdate.startFlexibleUpdate();

  /// Google Play's own full-screen update.
  Future<AppUpdateResult> performImmediate() =>
      InAppUpdate.performImmediateUpdate();

  Future<void> install() => InAppUpdate.completeFlexibleUpdate();
}

/// Tells players about new versions on Google Play.
///
/// * Checks shortly after launch and again when the player returns to the
///   app, because Android can keep a game in memory for days.
/// * A new version shows an in-game popup on Home (never over a puzzle).
///   UPDATE downloads in the background, or opens Play's full-screen update
///   where background updates aren't allowed.
/// * A finished download offers a restart, also on Home.
///
/// Everything is silent on failure: debug builds, sideloaded APKs, no Play
/// Store or no network leave the game running as usual. App data is never
/// touched.
class AppUpdateService with WidgetsBindingObserver {
  AppUpdateService._();

  static final AppUpdateService instance = AppUpdateService._();

  /// Root navigator, used to show the popups.
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// Shows a waiting popup as soon as the player is back on Home.
  static final NavigatorObserver navigatorObserver = _HomeWatcher();

  /// Time between checks while the app stays in memory.
  static const Duration recheckAfter = Duration(hours: 1);
  static const Duration retryAfter = Duration(minutes: 1);

  /// LATER keeps the "new version" popup away this long.
  static const Duration snooze = Duration(hours: 24);

  @visibleForTesting
  PlayUpdates play = const PlayUpdates();
  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  bool _started = false;
  bool _checking = false;
  bool _updating = false;
  bool _dialogOpen = false;

  /// A new version the player hasn't answered about yet.
  AppUpdateInfo? _available;
  bool _readyToInstall = false;
  DateTime? _nextCheck;
  DateTime? _snoozedUntil;

  /// Starts the service once per launch; the first check runs after
  /// [delay] so it never competes with app startup.
  void start({Duration delay = const Duration(seconds: 2)}) {
    if (_started || !play.supported) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    Future<void>.delayed(delay, checkForUpdate);
  }

  Future<void> checkForUpdate() async {
    if (!play.supported || _checking || _updating) return;
    _checking = true;
    try {
      final info = await play.check();
      _nextCheck = clock().add(recheckAfter);
      _available = null;
      if (info.installStatus == InstallStatus.downloaded) {
        _readyToInstall = true;
      } else if (info.updateAvailability ==
              UpdateAvailability.updateAvailable &&
          (info.flexibleUpdateAllowed || info.immediateUpdateAllowed)) {
        _available = info;
      } else if (info.updateAvailability ==
          UpdateAvailability.developerTriggeredUpdateInProgress) {
        // Still downloading from an earlier launch: look again soon.
        _nextCheck = clock().add(retryAfter);
      }
      showPending();
    } catch (e) {
      // No network, or not installed from Play.
      _nextCheck = clock().add(retryAfter);
      debugPrint('AppUpdateService: update check skipped ($e)');
    } finally {
      _checking = false;
    }
  }

  /// Downloads in the background if Play allows it, otherwise (or if that
  /// fails to start) uses Play's full-screen update.
  Future<void> _update(AppUpdateInfo info) async {
    if (_updating) return;
    _updating = true;
    try {
      var result = AppUpdateResult.inAppUpdateFailed;
      if (info.flexibleUpdateAllowed) {
        result = await play.startFlexible();
        if (result == AppUpdateResult.success) _readyToInstall = true;
      }
      if (result == AppUpdateResult.inAppUpdateFailed &&
          info.immediateUpdateAllowed) {
        result = await play.performImmediate();
      }
      if (result == AppUpdateResult.userDeniedUpdate) _snooze();
    } catch (e) {
      debugPrint('AppUpdateService: update stopped ($e)');
    } finally {
      _updating = false;
      _nextCheck = clock().add(retryAfter);
    }
    showPending();
  }

  void _snooze() => _snoozedUntil = clock().add(snooze);

  /// Installs the downloaded update; Google Play restarts the app.
  Future<void> _install() async {
    try {
      await play.install();
    } catch (e) {
      debugPrint('AppUpdateService: install failed ($e)');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    showPending();
    final next = _nextCheck;
    if (next != null && !clock().isBefore(next)) unawaited(checkForUpdate());
  }

  /// Shows the popup that is waiting, if the player is on Home with nothing
  /// else open. Otherwise it is tried again on the next page change or
  /// return to the app.
  void showPending() {
    final info = _available;
    if (_dialogOpen || _updating) return;
    final until = _snoozedUntil;
    final askUpdate =
        info != null && (until == null || !clock().isBefore(until));
    if (!_readyToInstall && !askUpdate) return;
    // E.g. the ad consent form or a system sheet is in front.
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    final context = navigatorKey.currentContext;
    if (context == null || _topRouteName() != '/home') return;

    final Widget dialog;
    if (_readyToInstall) {
      dialog = UpdateReadyDialog(
        onRestart: _install,
        // Offered again on the next launch.
        onLater: () => _readyToInstall = false,
      );
    } else {
      dialog = UpdateAvailableDialog(
        onUpdate: () {
          _available = null;
          unawaited(_update(info!));
        },
        onLater: _snooze,
      );
    }
    _dialogOpen = true;
    showAppDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(canPop: false, child: dialog),
    ).whenComplete(() {
      _dialogOpen = false;
    });
  }

  static String? _topRouteName() {
    String? name;
    navigatorKey.currentState?.popUntil((route) {
      name = route.settings.name;
      return true;
    });
    return name;
  }

  @visibleForTesting
  void debugReset() {
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _started = _checking = _updating = _dialogOpen = _readyToInstall = false;
    _available = null;
    _nextCheck = _snoozedUntil = null;
    play = const PlayUpdates();
    clock = DateTime.now;
  }
}

class _HomeWatcher extends NavigatorObserver {
  void _changed() => WidgetsBinding.instance.addPostFrameCallback(
    (_) => AppUpdateService.instance.showPending(),
  );

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _changed();
}
