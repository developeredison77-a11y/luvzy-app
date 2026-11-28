import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/app/theme/app_theme.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/profile/domain/entities/demo_state.dart';
import 'package:luvzy_app/features/profile/presentation/state/demo_controller.dart';
import 'package:luvzy_app/features/session/session_controller.dart';

import 'fakes.dart';

/// A container wired to a fake transport and a signed-in session.
ProviderContainer testContainer(
  FakeTransport transport, {
  String profileType = 'boy',
  List<Override> overrides = const [],
}) {
  final container = ProviderContainer(
    overrides: [
      customerApiProvider.overrideWithValue(testApi(transport)),
      sessionControllerProvider.overrideWith(
        () => FixedSession(profileType: profileType),
      ),
      demoRepositoryProvider.overrideWithValue(MemoryDemoRepository()),
      ...overrides,
    ],
  );
  container
      .read(demoControllerProvider.notifier)
      .syncAccount(
        role: profileType == 'girl' ? DemoRole.girl : DemoRole.boy,
        name: 'Test',
      );
  return container;
}

/// Pumps [screen] inside a router so `context.go/push` work.
Future<ProviderContainer> pumpScreen(
  WidgetTester tester,
  Widget screen,
  FakeTransport transport, {
  String profileType = 'boy',
  List<Override> overrides = const [],
  Map<String, Widget> otherRoutes = const {},
  bool settle = true,
}) async {
  final container = testContainer(
    transport,
    profileType: profileType,
    overrides: overrides,
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(path: '/screen', builder: (context, state) => screen),
      for (final entry in otherRoutes.entries)
        GoRoute(path: entry.key, builder: (context, state) => entry.value),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        theme: buildAppTheme(),
        builder: (context, child) => Scaffold(body: child),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return container;
}

Map<String, Object?> member(
  int id,
  String name, {
  int age = 26,
  String city = 'Pune',
  String work = 'Designer',
  List<String> interests = const ['Music', 'Travel'],
  List<String> actions = const ['video', 'audio', 'chat'],
  int videoRate = 40,
  int audioRate = 20,
}) => {
  'id': id,
  'name': name,
  'age': age,
  'city': city,
  'bio': '$name loves long walks.',
  'work': work,
  'interests': interests,
  'photo': null,
  'role': 'girl',
  'online': true,
  'verified': true,
  'is_paid_host': true,
  'available_actions': actions,
  'video_coins_per_minute': videoRate,
  'audio_coins_per_minute': audioRate,
};

/// The flutter_test font (Ahem) is much wider than the real UI font, so dense
/// rows can report layout overflows that do not happen on a device. Call this
/// at the start of a widget test that renders such rows.
void ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}
