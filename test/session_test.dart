import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/app/router/app_router.dart';
import 'package:luvzy_app/app/router/app_routes.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/profile/domain/entities/demo_state.dart';
import 'package:luvzy_app/features/profile/presentation/state/demo_controller.dart';
import 'package:luvzy_app/features/session/session_controller.dart';

import 'support/fakes.dart';

void main() {
  late FakeTransport transport;
  late MemoryTokenStore tokens;
  late ProviderContainer container;

  ProviderContainer build() {
    final c = ProviderContainer(
      overrides: [
        customerApiProvider.overrideWithValue(
          testApi(transport, tokens: tokens),
        ),
        demoRepositoryProvider.overrideWithValue(MemoryDemoRepository()),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    transport = FakeTransport();
    tokens = MemoryTokenStore();
    container = build();
  });

  SessionController session() =>
      container.read(sessionControllerProvider.notifier);
  SessionState state() => container.read(sessionControllerProvider);

  test('starts unknown, then unauthenticated when there is no token', () async {
    expect(state().status, SessionStatus.unknown);
    await session().bootstrap();
    expect(state().status, SessionStatus.unauthenticated);
    expect(transport.requests, isEmpty);
    expect(container.read(demoControllerProvider).signedIn, isFalse);
  });

  test('a stored token is validated with GET /app/auth/me', () async {
    tokens.token = 'good';
    transport.reply('GET', '/app/auth/me', 200, {
      'user': {
        'id': 7,
        'name': 'Ananya',
        'profile_type': 'girl',
        'city': 'Kochi',
      },
    });
    await session().bootstrap();
    expect(state().status, SessionStatus.authenticated);
    expect(state().user?.id, 7);
    final demo = container.read(demoControllerProvider);
    expect(demo.signedIn, isTrue);
    expect(demo.role, DemoRole.girl);
    expect(demo.name, 'Ananya');
    expect(
      transport.sent('GET', '/app/auth/me').single.headers['authorization'],
      'Bearer good',
    );
  });

  test(
    'a rejected token (401) is cleared and the member is signed out',
    () async {
      tokens.token = 'stale';
      transport.reply('GET', '/app/auth/me', 401, {
        'message': 'Unauthenticated.',
      });
      await session().bootstrap();
      expect(state().status, SessionStatus.unauthenticated);
      expect(tokens.token, isNull);
      expect(container.read(demoControllerProvider).signedIn, isFalse);
    },
  );

  test('an unreachable server keeps the token and continues offline', () async {
    tokens.token = 'good';
    transport.on(
      'GET',
      '/app/auth/me',
      (_) => throw const SocketException('x'),
    );
    await session().bootstrap();
    expect(state().status, SessionStatus.authenticated);
    expect(state().user, isNull);
    expect(tokens.token, 'good');
  });

  test('a later 401 from any call signs the member out', () async {
    tokens.token = 'good';
    transport
      ..reply('GET', '/app/auth/me', 200, {
        'user': {'id': 1, 'name': 'Ravi', 'profile_type': 'boy'},
      })
      ..reply('GET', '/wallet', 401, {'message': 'Unauthenticated.'});
    await session().bootstrap();
    expect(state().isAuthenticated, isTrue);
    await expectLater(
      container.read(customerApiProvider).get('/wallet'),
      throwsA(isA<CustomerApiException>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(state().status, SessionStatus.unauthenticated);
    expect(tokens.token, isNull);
  });

  test('markAuthenticated after login signs in and syncs the role', () {
    session().markAuthenticated({
      'id': 4,
      'name': 'Meera',
      'profile_type': 'girl',
      'notifications_enabled': true,
    }, contact: '+919999999999');
    expect(state().isAuthenticated, isTrue);
    expect(container.read(demoControllerProvider).role, DemoRole.girl);
    expect(
      container.read(demoControllerProvider).settings['notifications'],
      isTrue,
    );
    session().markSignedOut();
    expect(state().status, SessionStatus.unauthenticated);
    expect(container.read(demoControllerProvider).signedIn, isFalse);
  });

  group('sessionRedirect', () {
    test('holds every route on the boot screen until the session resolves', () {
      expect(
        sessionRedirect(SessionStatus.unknown, AppRoutes.home),
        AppRoutes.boot,
      );
      expect(sessionRedirect(SessionStatus.unknown, AppRoutes.boot), isNull);
    });

    test('signed-in members skip the welcome and login screens', () {
      expect(
        sessionRedirect(SessionStatus.authenticated, AppRoutes.boot),
        AppRoutes.home,
      );
      expect(
        sessionRedirect(SessionStatus.authenticated, AppRoutes.welcome),
        AppRoutes.home,
      );
      expect(
        sessionRedirect(SessionStatus.authenticated, AppRoutes.login),
        AppRoutes.home,
      );
      expect(
        sessionRedirect(SessionStatus.authenticated, AppRoutes.wallet),
        isNull,
      );
      expect(
        sessionRedirect(SessionStatus.authenticated, AppRoutes.register),
        isNull,
      );
      expect(
        sessionRedirect(SessionStatus.authenticated, AppRoutes.setup),
        isNull,
      );
    });

    test('signed-out members only reach the public screens', () {
      expect(
        sessionRedirect(SessionStatus.unauthenticated, AppRoutes.boot),
        AppRoutes.welcome,
      );
      expect(
        sessionRedirect(SessionStatus.unauthenticated, AppRoutes.home),
        AppRoutes.welcome,
      );
      expect(
        sessionRedirect(SessionStatus.unauthenticated, AppRoutes.wallet),
        AppRoutes.welcome,
      );
      expect(
        sessionRedirect(SessionStatus.unauthenticated, AppRoutes.liveCall),
        AppRoutes.welcome,
      );
      expect(
        sessionRedirect(SessionStatus.unauthenticated, AppRoutes.login),
        isNull,
      );
      expect(
        sessionRedirect(SessionStatus.unauthenticated, AppRoutes.register),
        isNull,
      );
      expect(
        sessionRedirect(SessionStatus.unauthenticated, AppRoutes.welcome),
        isNull,
      );
    });
  });
}
