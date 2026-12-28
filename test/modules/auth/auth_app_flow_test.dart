// The auth gate inside the real app: router redirects on every gate change,
// the signed-out notice toast, and the sign-in / Host Terms journeys.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/app.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/composition/app_module.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/core/storage/secure_storage_service.dart';
import 'package:luvzy_app/core/storage/token_store.dart';
import 'package:luvzy_app/injection_container.dart';
import 'package:luvzy_app/modules/auth/auth_module.dart';
import 'package:luvzy_app/modules/legal/legal_module.dart';
import 'package:luvzy_app/modules/settings/settings_module.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_reverb_client.dart';
import '../../fakes/legal/fake_legal_repository.dart';
import '../../helpers/pump_app.dart';

/// Stands in for the shell's Home until Wave 3.
class _HomeStub extends AppModule {
  const _HomeStub();

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => const Scaffold(body: Text('home-stub')),
    ),
  ];
}

const _modules = <AppModule>[
  AuthModule(),
  LegalModule(),
  SettingsModule(),
  _HomeStub(),
];

void main() {
  late FakeHttpAdapter adapter;

  /// Lets the fake API answer, then draws the result.
  /// (Requests started from a tap or a page build run in the test's fake
  /// clock, the app's start in real time: advance both.)
  Future<void> idle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Starts the app with [token] stored and the fake API answering.
  Future<void> boot(WidgetTester tester, {String? token}) async {
    FlutterSecureStorage.setMockInitialValues({
      if (token != null) SecureStorageService.apiTokenKey: token,
    });
    await initDependencyInjection(
      modules: _modules,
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
      await tester.pumpWidget(const LuvzyApp(modules: _modules));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await idle(tester);
  }

  /// Lets any toast run out.
  Future<void> finish(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  }

  setUp(() => adapter = FakeHttpAdapter());

  tearDown(() async {
    AppToast.dismiss();
    await resetServiceLocator();
  });

  testWidgets('a revoked token: welcome page, without a toast', (tester) async {
    adapter.reply('GET', '/auth/me', 401, {
      'message': 'Your account is not active.',
      'code': 'account_inactive',
    });
    await boot(tester, token: 'revoked');
    expect(find.text('Find your kind of conversation.'), findsOneWidget);
    // An admin suspended the account: admin changes never toast the member.
    expect(find.text('Your account is not active.'), findsNothing);
    expect(await tester.runAsync(() => sl<TokenStore>().read()), isNull);
    await finish(tester);
  });

  testWidgets('a girl waiting for verification lands on the waiting page', (
    tester,
  ) async {
    adapter.reply('GET', '/auth/me', 200, {
      'user': userJson(
        id: 2,
        name: 'Ananya Rao',
        verification: 'pending',
        hostTerms: hostTermsJson(status: 'accepted'),
      ),
    });
    await boot(tester, token: 'good');
    expect(find.text('Your profile is being verified'), findsOneWidget);
    expect(find.text('Waiting for verification'), findsOneWidget);
  });

  testWidgets('OTP sign-in from the welcome page ends on Home', (tester) async {
    adapter
      ..reply('POST', '/auth/otp/request', 202, {
        'challenge_id': '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
        'message': 'Demo mode: use 123456 as your verification code.',
      })
      ..reply('POST', '/auth/otp/verify', 200, {
        'token': 'fresh',
        'user': userJson(id: 1, name: 'Ravi', profileType: 'boy'),
      });
    await boot(tester);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '9876543210');
    await tester.tap(find.text('Send verification code'));
    await idle(tester);
    await tester.pumpAndSettle();
    expect(
      find.text('Demo mode: use 123456 as your verification code.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.tap(find.text('Verify and sign in'));
    await idle(tester);
    await idle(tester);
    await tester.pumpAndSettle();
    expect(find.text('home-stub'), findsOneWidget);
    expect(await tester.runAsync(() => sl<TokenStore>().read()), 'fresh');
  });

  testWidgets('Host Terms due: accept, and the router lets her in', (
    tester,
  ) async {
    var accepted = false;
    adapter
      ..on(
        'GET',
        '/auth/me',
        (_) => FakeResponse.json(200, {
          'user': userJson(
            id: 3,
            name: 'Meera',
            hostTerms: hostTermsJson(
              status: accepted ? 'accepted' : 'required',
            ),
          ),
        }),
      )
      ..reply('GET', '/documents/terms-of-service', 200, LegalFixtures.terms())
      ..on('POST', '/host-terms/acceptance', (request) {
        accepted = true;
        return FakeResponse.json(200, {
          'host_terms': hostTermsJson(status: 'accepted'),
        });
      })
      ..reply('GET', '/wallet', 403, {
        'message': 'Please accept the Host Terms.',
        'code': 'host_terms_required',
      });
    await boot(tester, token: 'good');
    await idle(tester);
    expect(find.text('Our Host Terms have been updated'), findsOneWidget);
    expect(find.text('Version 2026-11-24'), findsOneWidget);

    final consent = find.text(
      'I have read and accept the Host Terms & Conditions.',
    );
    await tester.ensureVisible(consent);
    await tester.tap(consent);
    await tester.pump();
    await tester.ensureVisible(find.text('Accept and continue'));
    await tester.tap(find.text('Accept and continue'));
    await idle(tester);
    await idle(tester);
    final sent = adapter.sent('POST', '/host-terms/acceptance').single;
    expect(sent.json, {'version': '2026-11-24', 'accepted': true});
    await tester.pumpAndSettle();
    expect(find.text('home-stub'), findsOneWidget);
    await finish(tester);
  });
}
