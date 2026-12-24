import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/phone/phone_auth_service.dart';
import 'package:luvzy_app/modules/auth/domain/entities/otp.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/request_otp.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/verify_otp.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/login/presentation/bloc/login_bloc.dart';
import 'package:luvzy_app/modules/auth/login/presentation/bloc/login_event.dart';
import 'package:luvzy_app/modules/auth/login/presentation/bloc/login_state.dart';
import 'package:luvzy_app/modules/auth/login/presentation/pages/login_page.dart';
import 'package:luvzy_app/modules/auth/login/presentation/widgets/indian_mobile_input_formatter.dart';
import 'package:luvzy_app/modules/auth/otp/presentation/bloc/otp_bloc.dart';
import 'package:luvzy_app/modules/auth/otp/presentation/bloc/otp_event.dart';
import 'package:luvzy_app/modules/auth/otp/presentation/bloc/otp_state.dart';
import 'package:luvzy_app/modules/auth/otp/presentation/pages/otp_page.dart';
import 'package:luvzy_app/modules/auth/otp/presentation/widgets/otp_code_field.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/fake_phone_auth_service.dart';
import '../../fakes/auth/router_harness.dart';

const _args = OtpArgs(phone: '+919876543210', challengeId: 'c1');

List<BlocProvider> _gate(FakeAuthRepository repository) => [
  BlocProvider<AuthGateBloc>(create: (_) => gateFor(repository, HookLog())),
];

List<RouteBase> _routes(
  FakeAuthRepository repository,
  FakePhoneAuthService phoneAuth,
) => [
  GoRoute(
    path: AppRoutes.login,
    builder: (context, state) => BlocProvider(
      create: (_) => LoginBloc(
        requestLoginOtp: RequestLoginOtp(repository),
        requestPhoneLinkOtp: RequestPhoneLinkOtp(repository),
        phoneAuth: phoneAuth,
      ),
      child: const LoginPage(),
    ),
  ),
  GoRoute(
    path: AppRoutes.otp,
    builder: (context, state) => BlocProvider(
      create: (_) => OtpBloc(
        verifyLoginOtp: VerifyLoginOtp(repository),
        verifyPhoneLinkOtp: VerifyPhoneLinkOtp(repository),
        phone: _args.phone,
        challengeId: _args.challengeId,
        link: false,
        phoneAuth: phoneAuth,
      ),
      child: const OtpPage(args: _args),
    ),
  ),
  stubRoute(AppRoutes.welcome),
];

void main() {
  late FakeAuthRepository repository;

  setUp(() => repository = FakeAuthRepository());
  tearDown(() => repository.dispose());

  Future<void> pumpPage(
    WidgetTester tester,
    FakePhoneAuthService phoneAuth,
    String initial,
  ) => pumpRouter(
    tester,
    providers: _gate(repository),
    routes: _routes(repository, phoneAuth),
    initial: initial,
    initialExtra: initial == AppRoutes.otp ? _args : null,
  );

  String phoneText(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  group('phone hint', () {
    for (final (hint, digits) in [
      ('+919876543210', '9876543210'),
      ('919876543210', '9876543210'),
      ('09876543210', '9876543210'),
      ('+91 98765-43210', '9876543210'),
    ]) {
      testWidgets('$hint fills the field and is not submitted', (tester) async {
        final phoneAuth = FakePhoneAuthService(hint: hint);
        await pumpPage(tester, phoneAuth, AppRoutes.login);
        expect(phoneText(tester), digits);
        expect(phoneAuth.hintCalls, 1);
        expect(repository.requestedPhones, isEmpty);
      });
    }

    for (final hint in [null, '', '+911234567890', '+14155550123', 'abc']) {
      testWidgets('$hint leaves the field empty without a toast', (
        tester,
      ) async {
        final phoneAuth = FakePhoneAuthService(hint: hint);
        await pumpPage(tester, phoneAuth, AppRoutes.login);
        expect(phoneText(tester), '');
        expect(find.byType(SnackBar), findsNothing);
      });
    }

    testWidgets('typed text is never overwritten by a late hint', (
      tester,
    ) async {
      final completer = Completer<String?>();
      final phoneAuth = FakePhoneAuthService(hintCompleter: completer);
      await pumpPage(tester, phoneAuth, AppRoutes.login);
      await tester.enterText(find.byType(TextField), '98');
      completer.complete('+919876543210');
      await tester.pumpAndSettle();
      expect(phoneText(tester), '98');
    });

    test('fromHint rejects numbers that are not Indian mobiles', () {
      expect(IndianMobileInputFormatter.fromHint('+915876543210'), isNull);
      expect(IndianMobileInputFormatter.fromHint('98765'), isNull);
      expect(IndianMobileInputFormatter.fromHint(null), isNull);
      // Another country's mobile is never taken for an Indian one.
      expect(IndianMobileInputFormatter.fromHint('+447911123456'), isNull);
      expect(IndianMobileInputFormatter.fromHint('+14155550199'), isNull);
      expect(IndianMobileInputFormatter.fromHint('+9719876543210'), isNull);
    });

    test('fromHint accepts the formats Google returns', () {
      for (final value in [
        '9876543210',
        '09876543210',
        '+919876543210',
        '91 98765-43210',
        '00919876543210',
        // A SIM that stores 91… (no +) gets the phone's region code in front:
        // +91 again, or +44 on a phone set to the UK (seen on a Realme RMX5250).
        '+91919876543210',
        '+44919876543210',
        '+1919876543210',
        '+91 0 98765 43210',
      ]) {
        expect(IndianMobileInputFormatter.fromHint(value), '9876543210');
      }
    });
  });

  group('SMS consent', () {
    final boxes = find.descendant(
      of: find.byType(OtpCodeField),
      matching: find.byType(TextField),
    );

    testWidgets('a code fills the boxes and submits once', (tester) async {
      final phoneAuth = FakePhoneAuthService();
      await pumpPage(tester, phoneAuth, AppRoutes.otp);
      expect(phoneAuth.starts, 1);
      phoneAuth.emitCode('123456');
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        expect(
          tester.widget<TextField>(boxes.at(i)).controller?.text,
          '${i + 1}',
        );
      }
      phoneAuth.emitCode('123456');
      await tester.pump();
      expect(repository.verifications, [
        ['+919876543210', 'c1', '123456'],
      ]);
    });

    testWidgets('a code buffered before the page opened submits once', (
      tester,
    ) async {
      // A refused code leaves the page idle, so the router settles.
      repository.onVerifyLoginOtp = (_, _, _) async =>
          throw const Failure(FailureKind.unknown);
      final phoneAuth = FakePhoneAuthService()..emitCode('654321');
      await pumpPage(tester, phoneAuth, AppRoutes.otp);
      await tester.pumpAndSettle();
      expect(repository.verifications, [
        ['+919876543210', 'c1', '654321'],
      ]);
    });

    testWidgets('no code does nothing', (tester) async {
      final phoneAuth = FakePhoneAuthService();
      await pumpPage(tester, phoneAuth, AppRoutes.otp);
      await tester.pump(const Duration(seconds: 1));
      expect(repository.verifications, isEmpty);
      expect(tester.widget<TextField>(boxes.first).controller?.text, '');
    });

    testWidgets('a wrong code is not sent again on its own', (tester) async {
      repository.onVerifyLoginOtp = (_, _, _) async => throw const Failure(
        FailureKind.validation,
        fieldErrors: {
          'otp': ['The code is not valid.'],
        },
      );
      final phoneAuth = FakePhoneAuthService();
      await pumpPage(tester, phoneAuth, AppRoutes.otp);
      phoneAuth.emitCode('000000');
      await tester.pumpAndSettle();
      expect(find.text('The code is not valid.'), findsOneWidget);
      phoneAuth.emitCode('000000');
      await tester.pumpAndSettle();
      expect(repository.verifications.length, 1);
    });

    testWidgets('a code while verifying is not submitted again', (
      tester,
    ) async {
      final gate = Completer<void>();
      repository.onVerifyLoginOtp = (_, _, _) async {
        await gate.future;
        throw const Failure(FailureKind.unknown);
      };
      final phoneAuth = FakePhoneAuthService();
      await pumpPage(tester, phoneAuth, AppRoutes.otp);
      phoneAuth.emitCode('111111');
      await tester.pump();
      await tester.pump();
      phoneAuth.emitCode('222222');
      await tester.pump();
      await tester.pump();
      expect(repository.verifications.length, 1);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('leaving the page stops the listener', (tester) async {
      final phoneAuth = FakePhoneAuthService();
      final router = await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository, phoneAuth),
        initial: AppRoutes.otp,
        initialExtra: _args,
      );
      router.go(AppRoutes.welcome);
      await tester.pumpAndSettle();
      await tester.pump();
      expect(phoneAuth.stops, 1);
    });

    testWidgets('fill sets six boxes and ignores extra digits', (tester) async {
      final key = GlobalKey<OtpCodeFieldState>();
      final changes = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OtpCodeField(key: key, onChanged: changes.add),
          ),
        ),
      );
      key.currentState!.fill('12 34567');
      await tester.pump();
      expect(key.currentState!.code, '123456');
      expect(changes.last, '123456');
    });
  });

  group('LoginBloc phone hint', () {
    LoginBloc build(FakePhoneAuthService phoneAuth) => LoginBloc(
      requestLoginOtp: RequestLoginOtp(repository),
      requestPhoneLinkOtp: RequestPhoneLinkOtp(repository),
      phoneAuth: phoneAuth,
    );

    test('a valid hint is emitted as digits, once', () async {
      final phoneAuth = FakePhoneAuthService(hint: '+919876543210');
      final bloc = build(phoneAuth);
      final states = <LoginState>[];
      final sub = bloc.stream.listen(states.add);
      bloc
        ..add(const LoginPhoneHintRequested())
        ..add(const LoginPhoneHintRequested());
      await pumpEventQueue();
      expect(states, [const LoginPhoneHinted('9876543210')]);
      expect(phoneAuth.hintCalls, 1);
      await sub.cancel();
      await bloc.close();
    });

    for (final hint in [null, '', '+911234567890', '+14155550123']) {
      test('$hint is ignored', () async {
        final bloc = build(FakePhoneAuthService(hint: hint));
        final states = <LoginState>[];
        final sub = bloc.stream.listen(states.add);
        bloc.add(const LoginPhoneHintRequested());
        await pumpEventQueue();
        expect(states, isEmpty);
        await sub.cancel();
        await bloc.close();
      });
    }

    test('typing before the hint arrives wins', () async {
      final completer = Completer<String?>();
      final bloc = build(FakePhoneAuthService(hintCompleter: completer));
      final states = <LoginState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(const LoginPhoneHintRequested());
      await pumpEventQueue();
      bloc.add(const LoginFieldEdited('phone'));
      await pumpEventQueue();
      completer.complete('+919876543210');
      await pumpEventQueue();
      expect(states, isEmpty);
      await sub.cancel();
      await bloc.close();
    });
  });

  group('LoginBloc consent session', () {
    LoginBloc build(FakePhoneAuthService phoneAuth) => LoginBloc(
      requestLoginOtp: RequestLoginOtp(repository),
      requestPhoneLinkOtp: RequestPhoneLinkOtp(repository),
      phoneAuth: phoneAuth,
    );

    test('start comes before the request and a success keeps it', () async {
      final phoneAuth = FakePhoneAuthService();
      repository.onRequestLoginOtp = (phone) async {
        phoneAuth.log.add('request');
        return const OtpChallenge(challengeId: 'c1');
      };
      final bloc = build(phoneAuth);
      bloc.add(const LoginCodeRequested(phoneDigits: '9876543210'));
      await pumpEventQueue();
      expect(phoneAuth.log, ['start', 'request']);
      expect(phoneAuth.stops, 0);
      await bloc.close();
    });

    test('the phone link request starts first too', () async {
      final phoneAuth = FakePhoneAuthService();
      repository.onRequestPhoneLinkOtp = (_, _, _) async {
        phoneAuth.log.add('request');
        return const OtpChallenge(challengeId: 'c1');
      };
      final bloc = build(phoneAuth);
      bloc.add(
        const LoginCodeRequested(
          phoneDigits: '9876543210',
          email: 'a@b.co',
          password: 'secret',
        ),
      );
      await pumpEventQueue();
      expect(phoneAuth.log, ['start', 'request']);
      await bloc.close();
    });

    test('a failed request stops the session', () async {
      final phoneAuth = FakePhoneAuthService();
      repository.onRequestLoginOtp = (_) async =>
          throw const Failure(FailureKind.unknown);
      final bloc = build(phoneAuth);
      bloc.add(const LoginCodeRequested(phoneDigits: '9876543210'));
      await pumpEventQueue();
      expect(phoneAuth.log, ['start', 'stop']);
      expect(phoneAuth.stops, 1);
      await bloc.close();
    });
  });

  group('OtpBloc consent', () {
    OtpBloc build(FakePhoneAuthService phoneAuth) => OtpBloc(
      verifyLoginOtp: VerifyLoginOtp(repository),
      verifyPhoneLinkOtp: VerifyPhoneLinkOtp(repository),
      phone: _args.phone,
      challengeId: _args.challengeId,
      link: false,
      phoneAuth: phoneAuth,
    );

    test('a code buffered before the bloc existed is received once', () async {
      final phoneAuth = FakePhoneAuthService()..emitCode('123456');
      final bloc = build(phoneAuth);
      final states = <OtpState>[];
      final sub = bloc.stream.listen(states.add);
      await pumpEventQueue();
      expect(states, [const OtpCodeReceived('123456')]);
      await sub.cancel();
      await bloc.close();
    });

    test('the same code is not handed over twice', () async {
      final phoneAuth = FakePhoneAuthService();
      final bloc = build(phoneAuth);
      final states = <OtpState>[];
      final sub = bloc.stream.listen(states.add);
      phoneAuth
        ..emitCode('123456')
        ..emitCode('123456');
      await pumpEventQueue();
      expect(states, [const OtpCodeReceived('123456')]);
      await sub.cancel();
      await bloc.close();
    });

    test('a code while verifying is ignored', () async {
      final gate = Completer<void>();
      repository.onVerifyLoginOtp = (_, _, _) async {
        await gate.future;
        throw const Failure(FailureKind.unknown);
      };
      final phoneAuth = FakePhoneAuthService();
      final bloc = build(phoneAuth);
      bloc.add(const OtpSubmitted('000000'));
      await pumpEventQueue();
      expect(bloc.state, isA<OtpVerifying>());
      phoneAuth.emitCode('123456');
      await pumpEventQueue();
      expect(bloc.state, isA<OtpVerifying>());
      gate.complete();
      await pumpEventQueue();
      await bloc.close();
    });

    test('close stops the listen it started', () async {
      final phoneAuth = FakePhoneAuthService();
      final bloc = build(phoneAuth);
      await pumpEventQueue();
      expect(phoneAuth.starts, 1);
      await bloc.close();
      expect(phoneAuth.stops, 1);
    });

    test('an old bloc closing does not stop a newer session', () async {
      final phoneAuth = FakePhoneAuthService();
      final old = build(phoneAuth);
      await pumpEventQueue();
      final newer = build(phoneAuth);
      await pumpEventQueue();
      await old.close();
      expect(phoneAuth.stops, 0);
      await newer.close();
      expect(phoneAuth.stops, 1);
    });
  });

  group('MethodChannelPhoneAuthService', () {
    const channel = MethodChannel('luvzy/phone_auth');
    late List<String> native;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      native = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            native.add(call.method);
            return null;
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    Future<void> nativeSends(String code) async {
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            const StandardMethodCodec().encodeMethodCall(
              MethodCall('smsCode', code),
            ),
            (_) {},
          );
    }

    test('a code with no listener is replayed once to the first', () async {
      final service = MethodChannelPhoneAuthService(android: true);
      await service.start();
      await nativeSends('123456');
      final first = <String>[];
      final sub = service.codes.listen(first.add);
      await pumpEventQueue();
      expect(first, ['123456']);
      await sub.cancel();
      final second = <String>[];
      final sub2 = service.codes.listen(second.add);
      await pumpEventQueue();
      expect(second, isEmpty);
      await sub2.cancel();
    });

    test('a stale session cannot stop a newer one', () async {
      final service = MethodChannelPhoneAuthService(android: true);
      final old = await service.start();
      final newer = await service.start();
      await service.stop(old);
      expect(native.where((m) => m == 'stopSmsConsent'), isEmpty);
      await service.stop(newer);
      expect(native.where((m) => m == 'stopSmsConsent'), hasLength(1));
    });

    test('does nothing off Android', () async {
      final service = MethodChannelPhoneAuthService(android: false);
      final session = await service.start();
      await service.stop(session);
      expect(await service.phoneHint(), isNull);
      expect(native, isEmpty);
    });
  });
}
