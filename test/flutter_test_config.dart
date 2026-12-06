import 'dart:async';

import 'package:luvzy_app/shared/widgets/skeletons.dart';

/// Runs before every test file. The skeleton shimmer repeats forever, which
/// would make `pumpAndSettle` time out, so it is off for the whole suite.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Skeletons.animate = false;
  await testMain();
}
