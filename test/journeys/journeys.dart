// The app journeys, written once: `test/journeys/app_journeys_test.dart` runs
// them with plain `flutter test`, `integration_test/app_journeys_test.dart`
// on a device. Both boot the real `appModules` over a fake API and a fake
// realtime hub, so no backend or network is needed.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/app.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/config/app_env.dart';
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

/// Registers the journeys as tests in the caller's binding.
void defineJourneys() {
  late FakeHttpAdapter adapter;

  /// Lets the fake API answer, then draws the result. Requests started from
  /// a tap or a page build run in the test's fake clock, the app's start in
  /// real time: advance both.
  Future<void> idle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Starts the whole app with [token] stored and the fake API answering.
  Future<void> boot(WidgetTester tester, {String? token}) async {
    FlutterSecureStorage.setMockInitialValues({
      if (token != null) SecureStorageService.apiTokenKey: token,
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

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await idle(tester);
    await tester.pumpAndSettle();
  }

  /// What every signed-in screen of a boy asks the server for.
  void serveMember(Map<String, Object?> user) {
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

  setUp(() => adapter = FakeHttpAdapter());

  tearDown(() async {
    AppToast.dismiss();
    await resetServiceLocator();
  });

  testWidgets(
    'J1: a new member verifies a number, registers, sets up and reaches Home',
    (tester) async {
      const registrationToken = '1234567890abcdefABCDEF1234';
      final member = userJson(id: 9, name: 'Taylor Sample', profileType: 'boy');
      adapter
        ..reply('POST', '/auth/otp/request', 202, {
          'challenge_id': '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
          'message': 'Enter the code we sent you.',
        })
        ..reply('POST', '/auth/otp/verify', 200, {
          'registration_required': true,
          'challenge_id': '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
          'registration_token': registrationToken,
        })
        ..reply('POST', '/auth/register', 201, {
          'token': 'member-token',
          'user': member,
        })
        ..reply('PATCH', '/home/profile', 200, {'message': 'Profile saved.'});
      serveMember(member);

      await boot(tester);
      expect(find.text('Find your kind of conversation.'), findsOneWidget);

      await tapText(tester, 'Get started');
      await tester.enterText(find.byType(TextFormField), '9876543210');
      await tapText(tester, 'Send verification code');
      expect(find.text('Enter the code we sent you.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '123456');
      await tapText(tester, 'Verify and sign in');

      // A new number continues to the registration form.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Taylor Sample',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'City'),
        'Bengaluru',
      );
      await tapText(tester, 'Boy');
      // The date of birth starts on today - 18 years; the picker keeps it.
      await tester.ensureVisible(find.byIcon(Icons.calendar_today_outlined));
      await tester.tap(find.byIcon(Icons.calendar_today_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tapText(
        tester,
        'I confirm I am 18 or older and accept the Terms and Privacy Policy.',
      );
      await tapText(
        tester,
        'I agree to the Terms of Service and Community Guidelines',
      );
      await tapText(tester, 'Create account');
      final register = adapter.sent('POST', '/auth/register').single.json;
      expect(register['registration_token'], registrationToken);
      expect(register['adult_consent'], true);
      expect(register['terms_accepted'], true);
      expect(register['account_type'], 'boy');
      expect(register['date_of_birth'], isA<String>());

      // The first-profile step asks for a date of birth.
      expect(find.text('Make it yours.'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.calendar_today_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Start discovering');
      expect(adapter.sent('PATCH', '/home/profile'), hasLength(1));

      // Home for a boy, inside the shell with its bottom navigation.
      await idle(tester);
      await tester.pumpAndSettle();
      expect(find.text('A PRIVATE SPACE TO CONNECT'), findsOneWidget);
      for (final tab in ['Home', 'Discover', 'Calls', 'Chats']) {
        expect(find.text(tab), findsWidgets, reason: 'nav tab $tab');
      }
      // Earnings is a host (girl) tab only, as on the website.
      expect(find.text('Earnings'), findsNothing);
      expect(
        await tester.runAsync(() => sl<TokenStore>().read()),
        'member-token',
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'J2: a boy opens My profile and Settings, turns notifications off and '
    'signs out',
    (tester) async {
      serveMember(userJson(id: 1, name: 'Ravi', profileType: 'boy'));
      adapter
        ..reply('PATCH', '/notification-preferences', 200, {
          'notifications_enabled': false,
        })
        ..reply('POST', '/auth/logout', 200, {});

      await boot(tester, token: 'good');
      expect(find.text('A PRIVATE SPACE TO CONNECT'), findsOneWidget);

      // The header avatar opens My profile.
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'My profile',
        ),
      );
      await idle(tester);
      await tester.pumpAndSettle();
      expect(find.text('Ravi'), findsWidgets);

      await tapText(tester, 'Settings');
      expect(find.text('Notifications'), findsWidgets);

      final toggle = find.widgetWithText(SwitchListTile, 'Notifications');
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      // Settings switches ask to confirm first.
      await tester.tap(find.text('Turn off'));
      await idle(tester);
      await tester.pumpAndSettle();
      expect(adapter.sent('PATCH', '/notification-preferences').single.json, {
        'notifications_enabled': false,
      });
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

      await tapText(tester, 'Sign out');
      await idle(tester);
      await idle(tester);
      await tester.pumpAndSettle();
      expect(adapter.sent('POST', '/auth/logout'), hasLength(1));
      expect(find.text('Find your kind of conversation.'), findsOneWidget);
      expect(await tester.runAsync(() => sl<TokenStore>().read()), isNull);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    },
  );
}
