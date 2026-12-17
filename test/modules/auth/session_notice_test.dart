// Account closure and the signed-out notice. Ports of the old
// test/safety_test.dart session scenarios handed over by W1b, plus the
// AccountClosedHandler that safety calls after POST /account/deletion.
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/auth_module.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/end_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/request_otp.dart';
import 'package:luvzy_app/modules/auth/gate/gate_redirect.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import 'package:luvzy_app/modules/auth/login/presentation/bloc/login_bloc.dart';
import 'package:luvzy_app/modules/auth/login/presentation/pages/login_page.dart';
import 'package:luvzy_app/modules/safety/domain/repositories/safety_repository.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/fake_phone_auth_service.dart';
import '../../fakes/auth/router_harness.dart';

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
    final resolved = gate.stream.firstWhere((s) => s is! AuthGateChecking);
    gate.add(const AuthGateStarted());
    await resolved.timeout(const Duration(seconds: 5));
    await settle();
  }

  group('account closed (AccountClosedHandler)', () {
    test('signs out with the server message and ends the session', () async {
      build(token: 'good');
      stack.adapter.reply('GET', '/auth/me', 200, {
        'user': userJson(id: 1, name: 'Ravi', profileType: 'boy'),
      });
      await start();
      expect(gate.state, isA<AuthGateActive>());

      // What safety does after POST /account/deletion succeeded.
      await stack.client.clearToken();
      final AccountClosedHandler handler = EndSession(stack.repository);
      await handler.accountClosed('Your account has been closed.');
      await settle();

      expect(
        gate.state,
        const AuthGateSignedOut(notice: 'Your account has been closed.'),
      );
      expect(hooks.ended, 1);
      expect(stack.tokens.token, isNull);
      expect(stack.adapter.sent('POST', '/auth/logout'), isEmpty);
      expect(gateRedirect(gate.state, AppRoutes.home), AppRoutes.welcome);
    });

    test('no message: signed out without a notice', () async {
      build(token: 'good');
      stack.adapter.reply('GET', '/auth/me', 200, {'user': userJson()});
      await start();
      await EndSession(stack.repository).accountClosed('  ');
      await settle();
      expect(gate.state, const AuthGateSignedOut());
    });

    test('the notice is cleared by the next sign-in', () async {
      build(token: 'good');
      stack.adapter
        ..reply('GET', '/auth/me', 200, {'user': userJson(id: 1)})
        ..reply('POST', '/auth/otp/verify', 200, {
          'token': 'new',
          'user': userJson(id: 2, name: 'Meera'),
        });
      await start();
      await EndSession(stack.repository).accountClosed('Closed.');
      await settle();
      expect(gate.state, const AuthGateSignedOut(notice: 'Closed.'));
      await stack.repository.verifyLoginOtp(
        phone: '+919999999999',
        challengeId: 'c',
        otp: '123456',
      );
      await settle();
      expect(gate.state, isA<AuthGateActive>());
      expect(gate.state.account?.id, 2);
    });
  });

  group('signed-out notice (old safety_test session group)', () {
    test('startup with a closed account shows the same message', () async {
      build(token: 'old');
      stack.adapter.reply('GET', '/auth/me', 401, {
        'message': 'Your account is not active.',
      });
      await start();
      expect(
        gate.state,
        const AuthGateSignedOut(notice: 'Your account is not active.'),
      );
    });

    test('a plain expired token signs out without a notice', () async {
      build(token: 'old');
      stack.adapter.reply('GET', '/auth/me', 401, {
        'message': 'Unauthenticated.',
      });
      await start();
      expect(gate.state, const AuthGateSignedOut());
    });

    test('the notice is cleared once shown and by the next sign-in', () async {
      build(token: 'old');
      stack.adapter.reply('GET', '/auth/me', 401, {
        'message': 'Your account is not active.',
      });
      await start();
      gate.add(const AuthGateNoticeShown());
      await settle();
      expect(gate.state, const AuthGateSignedOut());

      // Another expiry while signed out adds no notice.
      gate.add(const AuthGateSessionChanged(SessionEnded(notice: 'x')));
      await settle();
      expect(gate.state, const AuthGateSignedOut());
      gate.add(const AuthGateSessionChanged(SessionSignedIn(testBoy)));
      await settle();
      expect(gate.state, const AuthGateActive(account: testBoy));
    });
  });

  testWidgets('the sign-in screen clears the notice without a toast', (
    tester,
  ) async {
    final repository = FakeAuthRepository()
      ..onRestore = () async =>
          const SessionRejected(notice: 'Your account is not active.');
    // Created in real time: its event loop must not sit in the test clock.
    final gate = (await tester.runAsync(() async {
      final gate = gateFor(repository, HookLog());
      final resolved = gate.stream.first;
      gate.add(const AuthGateStarted());
      await resolved;
      return gate;
    }))!;
    await pumpRouter(
      tester,
      initial: AppRoutes.login,
      providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
      routes: [
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) => BlocProvider(
            create: (_) => LoginBloc(
              requestLoginOtp: RequestLoginOtp(repository),
              requestPhoneLinkOtp: RequestPhoneLinkOtp(repository),
              phoneAuth: FakePhoneAuthService(),
            ),
            child: const LoginPage(),
          ),
        ),
      ],
    );
    await tester.pump();
    // An admin suspended or closed the account: admin changes never toast the member.
    expect(find.text('Your account is not active.'), findsNothing);
    expect(gate.state, const AuthGateSignedOut());
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Your account is not active.'), findsNothing);
    AppToast.dismiss();
    await tester.runAsync(() async {
      await gate.close();
      await repository.dispose();
    });
  });

  test('the auth module registers the handler safety looks up', () {
    final locator = GetIt.asNewInstance();
    const AuthModule().register(locator);
    expect(locator.isRegistered<AccountClosedHandler>(), isTrue);
  });
}
