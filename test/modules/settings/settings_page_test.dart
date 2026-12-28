// The settings page: switches, links, sign out and the toasts of refused
// changes, on a routed page over the fake API; plus the auth gate sending a
// signed-out member to the welcome page.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/app.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/composition/app_module.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/lifecycle/call_activity.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/core/storage/secure_storage_service.dart';
import 'package:luvzy_app/core/storage/token_store.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/injection_container.dart';
import 'package:luvzy_app/modules/auth/auth_module.dart';
import 'package:luvzy_app/modules/legal/legal_module.dart';
import 'package:luvzy_app/modules/notifications/notifications_module.dart';
import 'package:luvzy_app/modules/profile/profile_module.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/bloc/settings_event.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/pages/settings_page.dart';
import 'package:luvzy_app/modules/settings/settings_module.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_reverb_client.dart';
import '../../fakes/settings/settings_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

/// Stands in for the shell's Home: a page with a way to Settings.
class _HomeStub extends AppModule {
  const _HomeStub();

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => Scaffold(
        body: TextButton(
          onPressed: () => context.go(AppRoutes.settings),
          child: const Text('home-stub'),
        ),
      ),
    ),
  ];
}

/// Taps the [title] switch and confirms the "Turn on / Turn off" dialog.
Future<void> toggle(WidgetTester tester, String title) async {
  await tester.tap(find.widgetWithText(SwitchListTile, title));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.textContaining(RegExp(r'^Turn (on|off)$')),
    ),
  );
}

void main() {
  group('page', () {
    late ModuleTestKit kit;
    late SettingsKit settings;
    late GoRouter router;

    setUp(() {
      kit = ModuleTestKit();
      settings = SettingsKit(kit);
    });

    tearDown(() async {
      AppToast.dismiss();
      await settings.dispose();
      await kit.dispose();
    });

    Future<void> open(WidgetTester tester, {bool inCall = false}) async {
      useTallScreen(tester);
      router = await pumpRouted(
        tester,
        mediaAuth: settings.profile.mediaAuth,
        initial: AppRoutes.settings,
        routes: [
          GoRoute(
            path: AppRoutes.settings,
            builder: (context, state) => BlocProvider(
              create: (_) =>
                  settings.bloc(callInProgress: () => inCall)
                    ..add(const SettingsStarted()),
              child: const SettingsPage(),
            ),
          ),
          stubRoute(AppRoutes.myProfile, 'my-profile-stub'),
          stubRoute(AppRoutes.help, 'help-stub'),
          stubRoute(AppRoutes.hostPlans, 'host-plans-stub'),
          stubRoute(AppRoutes.ratings, 'ratings-stub'),
          stubRoute(AppRoutes.supportRequests, 'support-stub'),
          stubRoute(AppRoutes.guidelines, 'guidelines-stub'),
          stubRoute(AppRoutes.terms, 'terms-stub'),
          stubRoute(AppRoutes.privacy, 'privacy-stub'),
        ],
      );
    }

    Switch switchOf(WidgetTester tester, String title) => tester.widget<Switch>(
      find.descendant(
        of: find.widgetWithText(SwitchListTile, title),
        matching: find.byType(Switch),
      ),
    );

    testWidgets('shows the server values, with the link list in order', (
      tester,
    ) async {
      settingsRoutes(kit, notifications: false, online: false);
      await open(tester);
      expect(find.text('Settings'), findsWidgets);
      expect(switchOf(tester, 'Notifications').value, isFalse);
      expect(switchOf(tester, 'Online availability').value, isFalse);
      // The local-only switches of the old page are gone.
      expect(find.text('Quiet mode'), findsNothing);
      expect(find.text('Profile visibility preview'), findsNothing);
      final titles = [
        'Help center',
        'Contact us',
        'Community Guidelines',
        'Terms of Service',
        'Privacy Policy',
      ];
      final tops = [
        for (final title in titles) tester.getTopLeft(find.text(title)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.text('Sign out'), findsOneWidget);
    });

    testWidgets('a switch asks first; Cancel keeps it and saves nothing', (
      tester,
    ) async {
      settingsRoutes(kit);
      await open(tester);
      await tester.tap(find.widgetWithText(SwitchListTile, 'Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Turn off Notifications?'), findsOneWidget);
      expect(
        find.text('You can change this again at any time in Settings.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(switchOf(tester, 'Notifications').value, isTrue);
      expect(kit.adapter.sent('PATCH', '/notification-preferences'), isEmpty);

      // Tapping outside the dialog cancels too.
      await tester.tap(find.widgetWithText(SwitchListTile, 'Notifications'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(switchOf(tester, 'Notifications').value, isTrue);
      expect(kit.adapter.sent('PATCH', '/notification-preferences'), isEmpty);
    });

    testWidgets('notifications PATCH, then the server value stays', (
      tester,
    ) async {
      settingsRoutes(kit);
      kit.adapter.reply('PATCH', '/notification-preferences', 200, {
        'notifications_enabled': false,
      });
      await open(tester);
      await toggle(tester, 'Notifications');
      await tester.pumpAndSettle();
      expect(
        kit.adapter.sent('PATCH', '/notification-preferences').single.json,
        {'notifications_enabled': false},
      );
      expect(switchOf(tester, 'Notifications').value, isFalse);
      expect(find.text('Notifications turned off.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a refused notifications change reverts with a toast', (
      tester,
    ) async {
      settingsRoutes(kit);
      kit.adapter.reply('PATCH', '/notification-preferences', 500, {
        'message': 'Could not save.',
      });
      await open(tester);
      await toggle(tester, 'Notifications');
      await tester.pumpAndSettle();
      expect(switchOf(tester, 'Notifications').value, isTrue);
      expect(find.text('Could not save.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a host sees Offline alerts and it PATCHes only its field', (
      tester,
    ) async {
      settingsRoutes(kit, offlineAlerts: true);
      kit.adapter.reply('PATCH', '/notification-preferences', 200, {
        'offline_alerts_enabled': false,
      });
      await open(tester);
      expect(
        find.text("Get a phone notification when you're switched offline."),
        findsOneWidget,
      );
      expect(switchOf(tester, 'Offline alerts').value, isTrue);
      await toggle(tester, 'Offline alerts');
      await tester.pumpAndSettle();
      expect(
        kit.adapter.sent('PATCH', '/notification-preferences').single.json,
        {'offline_alerts_enabled': false},
      );
      expect(switchOf(tester, 'Offline alerts').value, isFalse);
      expect(find.text('Offline alerts turned off.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a refused Offline alerts change reverts with a toast', (
      tester,
    ) async {
      settingsRoutes(kit, offlineAlerts: true);
      kit.adapter.reply('PATCH', '/notification-preferences', 500, {
        'message': 'Could not save.',
      });
      await open(tester);
      await toggle(tester, 'Offline alerts');
      await tester.pumpAndSettle();
      expect(switchOf(tester, 'Offline alerts').value, isTrue);
      expect(find.text('Could not save.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('Offline alerts is hidden for boys and when not offered', (
      tester,
    ) async {
      settingsRoutes(kit, role: 'boy', offlineAlerts: true);
      await open(tester);
      expect(find.text('Offline alerts'), findsNothing);
    });

    testWidgets('a host without the server flag sees no Offline alerts', (
      tester,
    ) async {
      settingsRoutes(kit);
      await open(tester);
      expect(find.text('Online availability'), findsOneWidget);
      expect(find.text('Offline alerts'), findsNothing);
    });

    testWidgets('promotional switch PATCHes only its field, then toasts', (
      tester,
    ) async {
      settingsRoutes(kit);
      kit.adapter.reply('PATCH', '/notification-preferences', 200, {
        'notifications_enabled': true,
        'promotional_notifications_enabled': false,
      });
      await open(tester);
      expect(
        find.text(
          'Offers and campaigns. Essential account, payment and call notifications are not affected.',
        ),
        findsOneWidget,
      );
      await toggle(tester, 'Promotional notifications');
      await tester.pumpAndSettle();
      expect(
        kit.adapter.sent('PATCH', '/notification-preferences').single.json,
        {'promotional_notifications_enabled': false},
      );
      expect(switchOf(tester, 'Promotional notifications').value, isFalse);
      expect(switchOf(tester, 'Notifications').value, isTrue);
      await settleToasts(tester);
    });

    testWidgets('a refused promotional change reverts with a toast', (
      tester,
    ) async {
      settingsRoutes(kit);
      kit.adapter.reply('PATCH', '/notification-preferences', 500, {
        'message': 'Could not save.',
      });
      await open(tester);
      await toggle(tester, 'Promotional notifications');
      await tester.pumpAndSettle();
      expect(switchOf(tester, 'Promotional notifications').value, isTrue);
      expect(find.text('Could not save.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a girl switches presence; a refusal reverts with a toast', (
      tester,
    ) async {
      settingsRoutes(kit);
      kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
      await open(tester);
      await toggle(tester, 'Online availability');
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('PATCH', '/home/presence').single.json, {
        'online': false,
      });
      expect(switchOf(tester, 'Online availability').value, isFalse);
      expect(find.text('You are offline now.'), findsOneWidget);
      await settleToasts(tester);

      kit.adapter.reply('PATCH', '/home/presence', 403, {
        'message': 'Not allowed.',
      });
      await toggle(tester, 'Online availability');
      await tester.pumpAndSettle();
      expect(switchOf(tester, 'Online availability').value, isFalse);
      expect(find.text('Not allowed.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a girl sees the three communication switches', (tester) async {
      settingsRoutes(kit, audio: false);
      await open(tester);
      expect(find.text('Calls and chat'), findsOneWidget);
      expect(find.text('Choose how boys can reach you.'), findsOneWidget);
      expect(switchOf(tester, 'Video calls').value, isTrue);
      expect(switchOf(tester, 'Audio calls').value, isFalse);
      expect(switchOf(tester, 'Chat').value, isTrue);
      expect(find.text('Boys can video call you.'), findsOneWidget);
      expect(find.text('Off: boys cannot audio call you.'), findsOneWidget);
      expect(find.text('Boys can message you.'), findsOneWidget);
    });

    testWidgets('a communication switch saves; a refusal reverts', (
      tester,
    ) async {
      settingsRoutes(kit);
      kit.adapter.reply('PATCH', '/home/communication', 200, {
        'communication': {
          'video_call_enabled': false,
          'audio_call_enabled': true,
          'chat_enabled': true,
        },
        'message': 'Saved.',
      });
      await open(tester);
      await toggle(tester, 'Video calls');
      await tester.pumpAndSettle();
      expect(switchOf(tester, 'Video calls').value, isFalse);
      expect(find.text('Off: boys cannot video call you.'), findsOneWidget);
      expect(find.text('Video calls turned off.'), findsOneWidget);
      await settleToasts(tester);

      kit.adapter.reply('PATCH', '/home/communication', 500, {
        'message': 'Could not save.',
      });
      await toggle(tester, 'Chat');
      await tester.pumpAndSettle();
      expect(switchOf(tester, 'Chat').value, isTrue);
      expect(find.text('Could not save.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a stale save shows one toast and the latest values', (
      tester,
    ) async {
      settingsRoutes(kit);
      kit.adapter.reply('PATCH', '/home/communication', 409, {
        'message': 'Your settings were changed elsewhere.',
        'code': 'stale_settings',
        'communication': {
          'video_call_enabled': true,
          'audio_call_enabled': false,
          'chat_enabled': true,
        },
        'changed': false,
        'toast': {
          'type': 'warning',
          'title': 'Settings',
          'message': 'Your settings were changed elsewhere.',
        },
      });
      await open(tester);
      await toggle(tester, 'Chat');
      await tester.pumpAndSettle();
      expect(
        find.text('Your settings were changed elsewhere.'),
        findsOneWidget,
      );
      expect(switchOf(tester, 'Audio calls').value, isFalse);
      expect(switchOf(tester, 'Chat').value, isTrue);
      await settleToasts(tester);
    });

    testWidgets('the last switch still on is disabled with a note', (
      tester,
    ) async {
      settingsRoutes(kit, video: false, audio: false);
      await open(tester);
      expect(switchOf(tester, 'Chat').value, isTrue);
      expect(switchOf(tester, 'Chat').onChanged, isNull);
      expect(
        find.text('Keep at least one way to reach you turned on.'),
        findsOneWidget,
      );
      expect(switchOf(tester, 'Video calls').onChanged, isNotNull);
    });

    testWidgets('a boy sees no communication switches', (tester) async {
      settingsRoutes(kit, role: 'boy');
      await open(tester);
      expect(find.text('Calls and chat'), findsNothing);
      expect(find.text('Video calls'), findsNothing);
      expect(find.text('Audio calls'), findsNothing);
    });

    testWidgets('a boy sees no presence switch', (tester) async {
      settingsRoutes(kit, role: 'boy');
      await open(tester);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Online availability'), findsNothing);
    });

    testWidgets('a girl sees Earnings and Host plans, not coins or Spotlight', (
      tester,
    ) async {
      settingsRoutes(kit);
      await open(tester);
      expect(find.text(english.commonNavEarnings), findsOneWidget);
      expect(find.text(english.hostPlansTitle), findsOneWidget);
      expect(find.text(english.ratingsTitle), findsOneWidget);
      expect(find.text(english.settingsLinkWalletTitle), findsNothing);
      expect(find.text(english.spotlightTitle), findsNothing);
    });

    testWidgets('a boy sees Buy coins and Featured Spotlight only', (
      tester,
    ) async {
      settingsRoutes(kit, role: 'boy');
      await open(tester);
      expect(find.text(english.settingsLinkWalletTitle), findsOneWidget);
      expect(find.text(english.spotlightTitle), findsOneWidget);
      expect(find.text(english.hostPlansTitle), findsNothing);
      expect(find.text(english.commonNavEarnings), findsNothing);
      expect(find.text(english.ratingsTitle), findsNothing);
    });

    testWidgets('the role links open their pages', (tester) async {
      settingsRoutes(kit);
      await open(tester);
      await tester.tap(find.text(english.hostPlansTitle));
      await tester.pumpAndSettle();
      expect(find.text('host-plans-stub'), findsOneWidget);
    });

    testWidgets('a girl opens her ratings from the links', (tester) async {
      settingsRoutes(kit);
      await open(tester);
      await tester.tap(find.text(english.ratingsTitle));
      await tester.pumpAndSettle();
      expect(find.text('ratings-stub'), findsOneWidget);
    });

    testWidgets('a failed load offers Retry', (tester) async {
      kit.adapter.reply('GET', '/auth/me', 500, {'message': 'Boom.'});
      await open(tester);
      expect(find.text('Boom.'), findsOneWidget);
      settingsRoutes(kit, role: 'boy');
      await tester.tap(find.text(english.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
    });

    testWidgets('each link opens its page', (tester) async {
      settingsRoutes(kit);
      await open(tester);
      for (final (title, stub) in const [
        ('Help center', 'help-stub'),
        ('Contact us', 'support-stub'),
        ('Community Guidelines', 'guidelines-stub'),
        ('Terms of Service', 'terms-stub'),
        ('Privacy Policy', 'privacy-stub'),
      ]) {
        await tester.ensureVisible(find.text(title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(find.text(stub), findsOneWidget, reason: title);
        router.pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('back with nothing to go back to opens My profile', (
      tester,
    ) async {
      settingsRoutes(kit);
      await open(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('my-profile-stub'), findsOneWidget);
    });

    testWidgets('sign out calls POST /auth/logout', (tester) async {
      settingsRoutes(kit);
      kit.adapter.reply('POST', '/auth/logout', 200, {});
      await open(tester);
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      // The button stays busy (an endless spinner), so settle by hand.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(kit.adapter.sent('POST', '/auth/logout'), hasLength(1));
      expect(await kit.tokens.read(), isNull);
    });

    testWidgets('during a call the Online switch is off-limits and sign out '
        'is refused with a toast', (tester) async {
      settingsRoutes(kit);
      await open(tester, inCall: true);
      expect(find.text(appText.presenceLockedInCallHint), findsOneWidget);
      final tile = find.widgetWithText(
        SwitchListTile,
        appText.settingsScreenOnlineTitle,
      );
      expect(tester.widget<SwitchListTile>(tile).onChanged, isNull);

      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.pump();
      await tester.pump();
      expect(find.text(appText.signOutInCallToast), findsOneWidget);
      // The same refusal again shows its toast again.
      await tester.pump(const Duration(seconds: 6));
      expect(find.text(appText.signOutInCallToast), findsNothing);
      await tester.tap(find.text('Sign out'));
      await tester.pump();
      await tester.pump();
      expect(find.text(appText.signOutInCallToast), findsOneWidget);
      expect(kit.adapter.sent('POST', '/auth/logout'), isEmpty);
      expect(await kit.tokens.read(), isNotNull);
      await tester.pump(const Duration(seconds: 4));
    });
  });

  group('in the app', () {
    const modules = <AppModule>[
      AuthModule(),
      LegalModule(),
      ProfileModule(),
      NotificationsModule(),
      SettingsModule(),
      _HomeStub(),
    ];
    late FakeHttpAdapter adapter;

    Future<void> idle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    setUp(() => adapter = FakeHttpAdapter());

    tearDown(() async {
      AppToast.dismiss();
      await resetServiceLocator();
    });

    testWidgets('sign out lands on the welcome page', (tester) async {
      adapter
        ..reply('GET', '/auth/me', 200, {
          'user': userJson(id: 1, name: 'Ravi', profileType: 'boy'),
        })
        ..reply('PATCH', '/notification-preferences', 200, {
          'notifications_enabled': false,
        })
        ..reply('POST', '/auth/logout', 200, {});
      FlutterSecureStorage.setMockInitialValues({
        SecureStorageService.apiTokenKey: 'good',
      });
      await initDependencyInjection(
        modules: modules,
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
        // This app has no calls module: no call is ever in progress.
        ..registerLazySingleton<CallActivity>(
          () => CallActivity(
            inProgress: () => false,
            triggers: const [],
            end: () {},
          ),
        )
        ..allowReassignment = false;
      await tester.runAsync(() async {
        await tester.pumpWidget(const LuvzyApp(modules: modules));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await idle(tester);
      expect(find.text('home-stub'), findsOneWidget);

      await tester.tap(find.text('home-stub'));
      await idle(tester);
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
      await toggle(tester, 'Notifications');
      await idle(tester);
      await tester.pumpAndSettle();
      expect(adapter.sent('PATCH', '/notification-preferences'), hasLength(1));

      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await idle(tester);
      await idle(tester);
      await tester.pumpAndSettle();
      expect(adapter.sent('POST', '/auth/logout'), hasLength(1));
      expect(find.text('Find your kind of conversation.'), findsOneWidget);
      expect(await tester.runAsync(() => sl<TokenStore>().read()), isNull);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });
  });
}
