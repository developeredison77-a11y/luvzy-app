// Real app (all modules, fake API): where the Random Call button of the
// shell's bottom navigation shows, and the host-only earnings routes for a
// boy.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/app.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/core/storage/secure_storage_service.dart';
import 'package:luvzy_app/core/storage/token_store.dart';
import 'package:luvzy_app/injection_container.dart';
import 'package:luvzy_app/modules/modules.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../fakes/auth/fake_auth_repository.dart';
import '../fakes/core/fake_http_adapter.dart';
import '../fakes/core/fake_reverb_client.dart';
import '../helpers/pump_app.dart';

void main() {
  late FakeHttpAdapter adapter;

  Future<void> idle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  void serve(Map<String, Object?> user) {
    adapter
      ..reply('GET', '/auth/me', 200, {'user': user})
      ..reply('GET', '/home', 200, {
        'profile': {'id': user['id'], 'name': user['name'], 'online': false},
      })
      ..reply('GET', '/home/profile/photo/status', 200, {
        'status': 'none',
        'reason': null,
        'submitted_at': null,
        'reviewed_at': null,
        'photo': null,
      })
      ..reply('GET', '/wallet', 200, {
        'data': {
          'balance': 610,
          'payments': {'enabled': false},
        },
      })
      ..reply('GET', '/notifications', 200, {
        'data': <Object?>[],
        'meta': {'current_page': 1, 'last_page': 1, 'unread_count': 0},
      })
      ..reply('GET', '/chat/unread-count', 200, {'unread_count': 0})
      ..reply('GET', '/home/active-profiles', 200, {
        'data': <Object?>[],
        'online_count': 0,
      })
      ..reply('GET', '/home/stories/settings', 200, {
        'enabled': true,
        'comments_enabled': true,
        'reactions_enabled': true,
      })
      ..reply('GET', '/home/stories', 200, {
        'data': <Object?>[],
        'next_cursor': null,
      })
      ..reply('GET', '/home/stories/mine', 200, {'data': <Object?>[]});
  }

  Future<void> boot(WidgetTester tester) async {
    FlutterSecureStorage.setMockInitialValues({
      SecureStorageService.apiTokenKey: 'good',
    });
    await initDependencyInjection(
      modules: appModules,
      env: const AppEnv(apiBaseUrl: testApiBase),
    );
    sl
      ..allowReassignment = true
      ..registerLazySingleton<DioApiClient>(
        () => DioApiClient(
          tokenStore: sl<TokenStore>(),
          env: sl(),
          adapter: adapter,
          requireHttps: false,
        ),
        dispose: (client) => client.dispose(),
      )
      ..registerLazySingleton<ReverbClient>(FakeReverbClient.new)
      ..allowReassignment = false;
    await tester.runAsync(() async {
      await tester.pumpWidget(const LuvzyApp());
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await idle(tester);
    await tester.pumpAndSettle();
  }

  GoRouter routerOf(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first));

  Future<void> goTo(WidgetTester tester, String location) async {
    routerOf(tester).go(location);
    await idle(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  String path(WidgetTester tester) =>
      routerOf(tester).routeInformationProvider.value.uri.path;

  final sticky = find.byKey(const ValueKey('sticky-random-call'));

  setUp(() => adapter = FakeHttpAdapter());
  tearDown(() async {
    AppToast.dismiss();
    await resetServiceLocator();
  });

  testWidgets('a boy: the Random Call button shows on Home and is gone on '
      'full-screen routes', (tester) async {
    serve(userJson(id: 1, name: 'Ravi', profileType: 'boy'));
    await boot(tester);
    expect(path(tester), AppRoutes.home);
    expect(sticky, findsOneWidget);

    for (final route in [
      AppRoutes.wallet,
      AppRoutes.walletPurchase,
      AppRoutes.settings,
      AppRoutes.createStory,
      // /call/live leaves to Home when no call is active, so it is not listed.
      AppRoutes.storyViewerFor(11),
      AppRoutes.notifications,
      AppRoutes.threadFor(9),
    ]) {
      await goTo(tester, route);
      expect(sticky, findsNothing, reason: route);
    }

    // Edit profile lives inside the shell: the navigation, and with it the
    // button, stays.
    await goTo(tester, AppRoutes.editProfile);
    expect(sticky, findsOneWidget, reason: AppRoutes.editProfile);

    await goTo(tester, AppRoutes.home);
    expect(sticky, findsOneWidget, reason: 'back on Home');
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a boy opening /earnings/withdraw (deep link) lands on Home', (
    tester,
  ) async {
    serve(userJson(id: 1, name: 'Ravi', profileType: 'boy'));
    await boot(tester);
    for (final target in [
      AppRoutes.withdraw,
      AppRoutes.earnings,
      AppRoutes.payoutAccount,
      '${AppRoutes.withdraw}/',
      '${AppRoutes.withdraw}?x=1',
    ]) {
      await goTo(tester, target);
      expect(path(tester), AppRoutes.home, reason: target);
    }
    // No earnings request was ever sent for a boy.
    expect(adapter.requests.where((r) => r.path.contains('/host/')), isEmpty);
    await tester.pump(const Duration(seconds: 4));
  });
}
