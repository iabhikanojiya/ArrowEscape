import 'package:in_app_update/in_app_update.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arrow_escape/services/app_update_service.dart';
import 'package:arrow_escape/widgets/update_ready_dialog.dart';

Route<void> _page(String name) => MaterialPageRoute(
      settings: RouteSettings(name: name),
      builder: (_) => Scaffold(body: Text('page $name')),
    );

class _FakePlay extends PlayUpdates {
  bool fail = false;
  bool flexible = true;
  UpdateAvailability availability = UpdateAvailability.updateAvailable;
  int checks = 0;
  final List<String> calls = [];

  @override
  bool get supported => true;

  @override
  Future<AppUpdateInfo> check() async {
    checks++;
    if (fail) throw Exception('offline');
    return AppUpdateInfo(
      updateAvailability: availability,
      immediateUpdateAllowed: true,
      immediateAllowedPreconditions: null,
      flexibleUpdateAllowed: flexible,
      flexibleAllowedPreconditions: null,
      availableVersionCode: 99,
      installStatus: InstallStatus.unknown,
      packageName: 'test',
      clientVersionStalenessDays: null,
      updatePriority: 0,
    );
  }

  @override
  Future<AppUpdateResult> startFlexible() async {
    calls.add('flexible');
    return AppUpdateResult.success;
  }

  @override
  Future<AppUpdateResult> performImmediate() async {
    calls.add('immediate');
    return AppUpdateResult.success;
  }

  @override
  Future<void> install() async => calls.add('install');
}

void main() {
  final service = AppUpdateService.instance;
  tearDown(service.debugReset);

  test('update service is a silent no-op where Play updates are unsupported',
      () async {
    service.start(delay: Duration.zero);
    await service.checkForUpdate();
  });

  group('with Google Play', () {
    late _FakePlay play;
    late DateTime now;

    Future<void> launch(WidgetTester tester) async {
      play = _FakePlay();
      now = DateTime(2027);
      service
        ..play = play
        ..clock = () => now;
      await tester.pumpWidget(MaterialApp(
        navigatorKey: AppUpdateService.navigatorKey,
        navigatorObservers: [AppUpdateService.navigatorObserver],
        initialRoute: '/home',
        onGenerateInitialRoutes: (_) => [_page('/home')],
        onGenerateRoute: (s) => _page(s.name!),
      ));
      service.start();
    }

    Future<void> comeBack(WidgetTester tester) async {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
    }

    Future<void> firstCheck(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }

    final popup = find.text('New Update!');
    final ready = find.text('Update Downloaded');

    testWidgets('offers, downloads and then restarts', (tester) async {
      await launch(tester);
      await firstCheck(tester);
      expect(popup, findsOneWidget);
      await tester.tap(find.text('UPDATE'));
      await tester.pumpAndSettle();
      expect(play.calls, ['flexible']);
      expect(ready, findsOneWidget);
      await tester.tap(find.text('RESTART'));
      await tester.pumpAndSettle();
      expect(play.calls, ['flexible', 'install']);
    });

    testWidgets('a failed check is tried again on return', (tester) async {
      await launch(tester);
      play.fail = true;
      await firstCheck(tester);
      expect(popup, findsNothing);
      play.fail = false;
      now = now.add(const Duration(minutes: 2));
      await comeBack(tester);
      expect(popup, findsOneWidget);
    });

    testWidgets('finds a version published while the app stayed in memory',
        (tester) async {
      await launch(tester);
      play.availability = UpdateAvailability.updateNotAvailable;
      await firstCheck(tester);
      play.availability = UpdateAvailability.updateAvailable;
      now = now.add(const Duration(minutes: 30));
      await comeBack(tester);
      expect(play.checks, 1);
      now = now.add(const Duration(hours: 1));
      await comeBack(tester);
      expect(popup, findsOneWidget);
    });

    testWidgets('waits for Home instead of covering a puzzle',
        (tester) async {
      await launch(tester);
      final navigator = AppUpdateService.navigatorKey.currentState!;
      navigator.pushNamed('/game');
      await firstCheck(tester);
      expect(play.checks, 1);
      expect(popup, findsNothing);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(popup, findsOneWidget);
    });

    testWidgets('LATER keeps it away for a day', (tester) async {
      await launch(tester);
      await firstCheck(tester);
      await tester.tap(find.text('LATER'));
      await tester.pumpAndSettle();
      now = now.add(const Duration(hours: 3));
      await comeBack(tester);
      expect(popup, findsNothing);
      now = now.add(const Duration(hours: 22));
      await comeBack(tester);
      expect(popup, findsOneWidget);
    });

    testWidgets('falls back to the full-screen update', (tester) async {
      await launch(tester);
      play.flexible = false;
      await firstCheck(tester);
      await tester.tap(find.text('UPDATE'));
      await tester.pumpAndSettle();
      expect(play.calls, ['immediate']);
      expect(ready, findsNothing);
    });
  });

  testWidgets('update-ready dialog: RESTART and LATER close and call back',
      (tester) async {
    var restarted = 0, later = 0;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => UpdateReadyDialog(
              onRestart: () => restarted++,
              onLater: () => later++,
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Update Downloaded'), findsOneWidget);
    await tester.tap(find.text('LATER'));
    await tester.pumpAndSettle();
    expect(find.text('Update Downloaded'), findsNothing);
    expect(later, 1);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RESTART'));
    await tester.pumpAndSettle();
    expect(restarted, 1);
    expect(find.text('Update Downloaded'), findsNothing);
  });
}
