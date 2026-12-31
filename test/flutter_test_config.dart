import 'dart:async';

import 'package:arrow_escape/widgets/app_motion.dart';

/// Endless loops would make pumpAndSettle wait forever.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  ambientMotionEnabled = false;
  await testMain();
}
