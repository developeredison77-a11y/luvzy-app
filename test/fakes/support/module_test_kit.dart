import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../core/fake_http_adapter.dart';
import '../core/fake_reverb_client.dart';
import '../core/memory_token_store.dart';

/// Shared test kit for the W1b modules (safety, notifications, support):
/// a fake API, a realtime hub over a fake socket, and a routed app.
class ModuleTestKit {
  ModuleTestKit({String? token = 'test-token'})
    : tokens = MemoryTokenStore(token) {
    ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase));
    api = testClient(adapter, tokens: tokens);
    hub = RealtimeHub(
      client: socket,
      sessionSignals: _signals.stream,
      debounce: Duration.zero,
    );
    // The session's own channel, so [pushUpdate] counts as the member's own
    // data changing (own-data watchers ignore the shared members channel).
    // The socket itself stays "down" (tests opt in with `socket.running`).
    unawaited(
      hub.start(userId: 1, role: 'boy', membersChannel: false).then((_) {
        socket
          ..running = false
          ..starts = 0;
      }),
    );
  }

  final adapter = FakeHttpAdapter();
  final MemoryTokenStore tokens;
  final socket = FakeReverbClient();
  final _signals = StreamController<SessionSignal>.broadcast();
  late final DioApiClient api;
  late final RealtimeHub hub;

  /// The server says [resources] changed (`member.page.updated`).
  void pushUpdate(List<String> resources) => socket.eventController.add(
    ReverbEvent(
      channel: 'private-App.Models.User.1',
      event: 'member.page.updated',
      data: {'resources': resources},
    ),
  );

  Future<void> dispose() async {
    await hub.dispose();
    await _signals.close();
  }
}

/// English strings, for checking texts outside widgets.
AppText get english => appText;

/// Pumps [routes] in a router app the way the app shows pages (dark theme,
/// app localizations, MediaAuth), starting at [initial].
Future<GoRouter> pumpRouted(
  WidgetTester tester, {
  required List<RouteBase> routes,
  required String initial,
  required MediaAuth mediaAuth,
  Locale locale = const Locale('en'),
}) async {
  final router = GoRouter(initialLocation: initial, routes: routes);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(
      value: mediaAuth,
      child: MaterialApp.router(
        theme: AppTheme.dark,
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

/// A placeholder page for routes a test only checks it reached.
GoRoute stubRoute(String path, String label) =>
    GoRoute(path: path, builder: (context, state) => Text(label));

/// Lets a shown toast run out so no timer or overlay entry outlives the
/// test.
Future<void> settleToasts(WidgetTester tester) async {
  await tester.pump(AppToast.displayDuration);
  await tester.pumpAndSettle();
}

/// Lets a pushed realtime update pass the hub (its debounce timer runs on
/// the real clock), then settles the page.
Future<void> letRealtimeArrive(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pumpAndSettle();
}

/// Repeats [letRealtimeArrive] until [done] holds (about 2 s at most), so a
/// loaded machine cannot outrun one fixed real-time wait.
Future<void> letRealtimeArriveUntil(
  WidgetTester tester,
  bool Function() done,
) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await letRealtimeArrive(tester);
  }
}

/// Lets the test screen be tall enough for long pages.
void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}
