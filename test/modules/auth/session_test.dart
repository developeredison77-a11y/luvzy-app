// Port of the old test/session_test.dart (SessionController +
// sessionRedirect) onto AuthGateBloc + AuthRepositoryImpl + gateRedirect.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_exception.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/verify_otp.dart';
import 'package:luvzy_app/modules/auth/gate/gate_redirect.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';

void main() {
  late AuthStack stack;
  late HookLog hooks;
  late AuthGateBloc gate;

  void build({String? token}) {
    stack = AuthStack(token: token);
    hooks = HookLog();
    gate = gateFor(stack.repository, hooks);
    addTearDown(() async {
      await gate.close();
      await stack.dispose();
    });
  }

  Future<void> start() async {
    final resolved = gate.stream.firstWhere(
      (state) => state is! AuthGateChecking,
    );
    gate.add(const AuthGateStarted());
    await resolved.timeout(const Duration(seconds: 5));
    await settle();
  }

  test('starts checking, then signed out when there is no token', () async {
    build();
    expect(gate.state, const AuthGateChecking());
    await start();
    expect(gate.state, const AuthGateSignedOut());
    expect(stack.adapter.requests, isEmpty);
    expect(hooks.started, isEmpty);
  });

  test('a stored token is validated with GET /auth/me', () async {
    build(token: 'good');
    stack.adapter.reply('GET', '/auth/me', 200, {
      'user': userJson(id: 7, name: 'Ananya', profileType: 'girl'),
    });
    await start();
    final state = gate.state as AuthGateActive;
    expect(state.account?.id, 7);
    expect(state.account?.name, 'Ananya');
    expect(state.account?.role, 'girl');
    expect(
      stack.adapter.sent('GET', '/auth/me').single.headers['authorization'],
      'Bearer good',
    );
    // The session (realtime, call polling) starts for that member.
    expect(hooks.started, [
      const SessionContext(userId: 7, role: 'girl', isActive: true),
    ]);
  });

  test(
    'a rejected token (401) is cleared and the member is signed out',
    () async {
      build(token: 'stale');
      stack.adapter.reply('GET', '/auth/me', 401, {
        'message': 'Unauthenticated.',
      });
      await start();
      // The bare Laravel 401 is not worth a notice.
      expect(gate.state, const AuthGateSignedOut());
      expect(stack.tokens.token, isNull);
      expect(hooks.started, isEmpty);
    },
  );

  test('an unreachable server keeps the token and continues offline', () async {
    build(token: 'good');
    stack.adapter.on(
      'GET',
      '/auth/me',
      (_) => throw const SocketException('x'),
    );
    await start();
    expect(gate.state, const AuthGateActive());
    expect(gate.state.account, isNull);
    expect(stack.tokens.token, 'good');
  });

  test('a later 401 from any call signs the member out', () async {
    build(token: 'good');
    stack.adapter
      ..reply('GET', '/auth/me', 200, {
        'user': userJson(id: 1, name: 'Ravi', profileType: 'boy'),
      })
      ..reply('GET', '/wallet', 401, {'message': 'Unauthenticated.'});
    await start();
    expect(gate.state, isA<AuthGateActive>());
    await expectLater(
      stack.client.get('/wallet'),
      throwsA(isA<ApiException>()),
    );
    await settle();
    expect(gate.state, const AuthGateSignedOut());
    expect(stack.tokens.token, isNull);
    expect(hooks.ended, 1);
  });

  test('signing in with a code signs in; signing out signs out', () async {
    build();
    await start();
    stack.adapter
      ..reply('POST', '/auth/otp/verify', 200, {
        'token': 'new-token',
        'user': userJson(id: 4, name: 'Meera', profileType: 'boy'),
      })
      ..reply('POST', '/auth/logout', 200, {'message': 'Signed out.'});
    await VerifyLoginOtp(stack.repository)(
      phone: '+919999999999',
      challengeId: 'c',
      otp: '123456',
    );
    await settle();
    expect((gate.state as AuthGateActive).account?.id, 4);
    expect(stack.tokens.token, 'new-token');
    expect(hooks.started.single.userId, 4);

    await SignOut(stack.repository)();
    await settle();
    expect(gate.state, const AuthGateSignedOut());
    expect(stack.tokens.token, isNull);
    expect(stack.adapter.sent('POST', '/auth/logout'), hasLength(1));
    expect(hooks.ended, 1);
  });

  group('gateRedirect (was sessionRedirect)', () {
    test('holds every route on the boot screen until the session resolves', () {
      const checking = AuthGateChecking();
      expect(gateRedirect(checking, AppRoutes.home), AppRoutes.boot);
      expect(gateRedirect(checking, AppRoutes.boot), isNull);
    });

    test('signed-in members skip the welcome and login screens', () {
      const active = AuthGateActive(account: testBoy);
      expect(gateRedirect(active, AppRoutes.boot), AppRoutes.home);
      expect(gateRedirect(active, AppRoutes.welcome), AppRoutes.home);
      expect(gateRedirect(active, AppRoutes.login), AppRoutes.home);
      expect(gateRedirect(active, AppRoutes.wallet), isNull);
      // Right after registration: the first-profile step.
      expect(gateRedirect(active, AppRoutes.register), AppRoutes.setup);
      expect(gateRedirect(active, AppRoutes.setup), isNull);
    });

    test('signed-out members only reach the public screens', () {
      const out = AuthGateSignedOut();
      expect(gateRedirect(out, AppRoutes.boot), AppRoutes.welcome);
      expect(gateRedirect(out, AppRoutes.home), AppRoutes.welcome);
      expect(gateRedirect(out, AppRoutes.wallet), AppRoutes.welcome);
      expect(gateRedirect(out, AppRoutes.liveCall), AppRoutes.welcome);
      expect(gateRedirect(out, AppRoutes.login), isNull);
      expect(gateRedirect(out, AppRoutes.register), isNull);
      expect(gateRedirect(out, AppRoutes.welcome), isNull);
    });
  });
}
