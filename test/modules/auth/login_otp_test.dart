import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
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
import 'package:luvzy_app/modules/auth/register/presentation/pages/register_page.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/fake_phone_auth_service.dart';
import '../../fakes/auth/router_harness.dart';

const _demo = 'Demo mode: use 123456 as your verification code.';

LoginBloc _loginBloc(FakeAuthRepository repository) => LoginBloc(
  requestLoginOtp: RequestLoginOtp(repository),
  requestPhoneLinkOtp: RequestPhoneLinkOtp(repository),
  phoneAuth: FakePhoneAuthService(),
);

OtpBloc _otpBloc(FakeAuthRepository repository, OtpArgs args) => OtpBloc(
  verifyLoginOtp: VerifyLoginOtp(repository),
  verifyPhoneLinkOtp: VerifyPhoneLinkOtp(repository),
  phone: args.phone,
  challengeId: args.challengeId,
  link: args.link,
  phoneAuth: FakePhoneAuthService(),
);

/// The login page reads the auth gate (signed-out notice); never started.
List<BlocProvider> _gate(FakeAuthRepository repository) => [
  BlocProvider<AuthGateBloc>(create: (_) => gateFor(repository, HookLog())),
];

List<RouteBase> _routes(FakeAuthRepository repository) => [
  GoRoute(
    path: AppRoutes.login,
    builder: (context, state) => BlocProvider(
      create: (_) => _loginBloc(repository),
      child: LoginPage(
        registration:
            state.uri.queryParameters[LoginPage.intentParam] ==
            LoginPage.registerIntent,
      ),
    ),
  ),
  GoRoute(
    path: AppRoutes.phoneLink,
    builder: (context, state) => BlocProvider(
      create: (_) => _loginBloc(repository),
      child: const LoginPage(link: true),
    ),
  ),
  for (final path in const [AppRoutes.otp, AppRoutes.phoneLinkOtp])
    GoRoute(
      path: path,
      builder: (context, state) {
        final args = state.extra! as OtpArgs;
        return BlocProvider(
          create: (_) => _otpBloc(repository, args),
          child: OtpPage(args: args),
        );
      },
    ),
  GoRoute(
    path: AppRoutes.register,
    builder: (context, state) => Scaffold(
      body: Text(
        'register:${(state.extra! as RegisterArgs).registrationToken}',
      ),
    ),
  ),
  stubRoute(AppRoutes.welcome),
];

void main() {
  late FakeAuthRepository repository;

  setUp(() => repository = FakeAuthRepository());
  tearDown(() => repository.dispose());

  group('LoginBloc', () {
    test('a code request sends the number and reports the challenge', () async {
      repository.onRequestLoginOtp = (_) async =>
          const OtpChallenge(challengeId: 'c1', serverMessage: _demo);
      final bloc = _loginBloc(repository);
      addTearDown(bloc.close);
      bloc.add(const LoginCodeRequested(phoneDigits: '9876543210'));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const LoginSubmitting(),
          const LoginCodeSent(
            challenge: OtpChallenge(challengeId: 'c1', serverMessage: _demo),
            phone: '+919876543210',
            isLink: false,
          ),
        ]),
      );
      expect(repository.requestedPhones, ['+919876543210']);
    });

    test('field errors stay until that field is edited', () async {
      const failure = Failure(
        FailureKind.validation,
        fieldErrors: {
          'email': ['Bad email.'],
          'phone': ['Bad phone.'],
        },
      );
      repository.onRequestPhoneLinkOtp = (_, _, _) async => throw failure;
      final bloc = _loginBloc(repository);
      addTearDown(bloc.close);
      final seen = expectLater(
        bloc.stream,
        emitsInOrder([
          const LoginSubmitting(),
          LoginFailure(failure, fieldErrors: failure.fieldErrors),
          const LoginFailure(
            failure,
            fieldErrors: {
              'email': ['Bad email.'],
            },
          ),
        ]),
      );
      bloc.add(
        const LoginCodeRequested(
          phoneDigits: '9876543210',
          email: 'a@b.c',
          password: 'x',
        ),
      );
      await pumpEventQueue();
      bloc.add(const LoginFieldEdited('phone'));
      await seen;
      expect(repository.linkRequests.single, ['a@b.c', 'x', '+919876543210']);
    });
  });

  group('OtpBloc', () {
    const args = OtpArgs(phone: '+919876543210', challengeId: 'c1');

    test('a known number signs in', () async {
      final bloc = _otpBloc(repository, args);
      addTearDown(bloc.close);
      bloc.add(const OtpSubmitted('123456'));
      await expectLater(
        bloc.stream,
        emitsInOrder([const OtpVerifying(), const OtpSignedInState()]),
      );
      expect(repository.verifications.single, [
        '+919876543210',
        'c1',
        '123456',
      ]);
    });

    test('a new number continues to registration', () async {
      const required = OtpRegistrationRequired(
        phone: '+919876543210',
        challengeId: 'c1',
        registrationToken: '1234567890abcdefABCDEF1234',
      );
      repository.onVerifyLoginOtp = (_, _, _) async => required;
      final bloc = _otpBloc(repository, args);
      addTearDown(bloc.close);
      bloc.add(const OtpSubmitted('123456'));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const OtpVerifying(),
          const OtpRegistrationNeeded(required),
        ]),
      );
    });

    test('a wrong code shows the otp field error; editing clears it', () async {
      const failure = Failure(
        FailureKind.validation,
        serverMessage: 'The code is not valid.',
        fieldErrors: {
          'otp': ['The code is not valid.'],
        },
      );
      repository.onVerifyLoginOtp = (_, _, _) async => throw failure;
      final bloc = _otpBloc(repository, args);
      addTearDown(bloc.close);
      bloc
        ..add(const OtpSubmitted('000000'))
        ..add(const OtpCodeEdited());
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const OtpVerifying(),
          const OtpFailure(failure, codeError: 'The code is not valid.'),
          const OtpFailure(failure),
        ]),
      );
    });

    test('double submits and short codes are ignored', () async {
      final bloc = _otpBloc(repository, args);
      addTearDown(bloc.close);
      bloc
        ..add(const OtpSubmitted('12345'))
        ..add(const OtpSubmitted('123456'))
        ..add(const OtpSubmitted('123456'));
      await bloc.stream.firstWhere((s) => s is OtpSignedInState);
      await Future<void>.delayed(Duration.zero);
      expect(repository.verifications, hasLength(1));
    });

    test('phone-link mode verifies the link', () async {
      var linked = 0;
      repository.onVerifyPhoneLinkOtp = (_, _, _) async {
        linked++;
        return testBoy;
      };
      final bloc = _otpBloc(
        repository,
        const OtpArgs(phone: '+919876543210', challengeId: 'l1', link: true),
      );
      addTearDown(bloc.close);
      bloc.add(const OtpSubmitted('654321'));
      await bloc.stream.firstWhere((s) => s is OtpSignedInState);
      expect(linked, 1);
    });
  });

  group('login page', () {
    testWidgets('an invalid number is caught before any request', (
      tester,
    ) async {
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.login,
      );
      await tester.enterText(find.byType(TextFormField), '12345');
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter exactly 10 digits for your mobile number.'),
        findsOneWidget,
      );
      expect(repository.requestedPhones, isEmpty);
    });

    testWidgets('the code request opens the OTP page with the demo notice', (
      tester,
    ) async {
      repository.onRequestLoginOtp = (_) async =>
          const OtpChallenge(challengeId: 'c1', serverMessage: _demo);
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.login,
      );
      await tester.enterText(find.byType(TextFormField), '+91 98765 43210');
      expect(find.text('9876543210'), findsOneWidget);
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      expect(repository.requestedPhones, ['+919876543210']);
      expect(find.text(_demo), findsOneWidget);
      expect(
        find.text('Enter the 6-digit code for +91 •••••• 3210.'),
        findsOneWidget,
      );
    });

    testWidgets('server field errors show under the field', (tester) async {
      repository.onRequestLoginOtp = (_) async => throw const Failure(
        FailureKind.validation,
        fieldErrors: {
          'phone': ['This number cannot receive codes.'],
        },
      );
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.login,
      );
      await tester.enterText(find.byType(TextFormField), '9876543210');
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      expect(find.text('This number cannot receive codes.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '987654321');
      await tester.pump();
      expect(find.text('This number cannot receive codes.'), findsNothing);
    });

    testWidgets('phone link asks for email, password and number', (
      tester,
    ) async {
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.phoneLink,
      );
      expect(find.text('Link your mobile number'), findsOneWidget);
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(3));
      await tester.enterText(fields.at(0), 'Asha@Example.com');
      await tester.enterText(fields.at(1), 'secret');
      await tester.enterText(fields.at(2), '9876543210');
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      expect(repository.linkRequests.single, [
        'asha@example.com',
        'secret',
        '+919876543210',
      ]);
      expect(find.text('Verify and link number'), findsOneWidget);
    });

    testWidgets('registration mode shows the verify copy', (tester) async {
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: LoginPage.registerLocation,
      );
      expect(find.text('Verify your mobile number'), findsOneWidget);
      // Owner decision: secure registration offers neither "Create an account"
      // nor "Link an existing account".
      expect(find.text('New to LUVZY? Create an account'), findsNothing);
      expect(find.text('First time? Link an existing account'), findsNothing);
    });
  });

  group('OTP page', () {
    const args = OtpArgs(
      phone: '+919876543210',
      challengeId: 'c1',
      notice: _demo,
    );

    testWidgets('a pasted code fills every box and is verified', (
      tester,
    ) async {
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.otp,
        initialExtra: args,
      );
      final boxes = find.descendant(
        of: find.byType(OtpCodeField),
        matching: find.byType(TextField),
      );
      expect(boxes, findsNWidgets(6));
      await tester.enterText(boxes.first, '123456');
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        expect(
          tester.widget<TextField>(boxes.at(i)).controller?.text,
          '${i + 1}',
        );
      }
      await tester.tap(find.text('Verify and sign in'));
      // Signed in: the page stays busy until the auth gate moves the app on.
      await tester.pump();
      await tester.pump();
      expect(repository.verifications.single, [
        '+919876543210',
        'c1',
        '123456',
      ]);
      expect(find.text('Please wait…'), findsOneWidget);
    });

    testWidgets('typing moves on; backspace on an empty box moves back', (
      tester,
    ) async {
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.otp,
        initialExtra: args,
      );
      final boxes = find.descendant(
        of: find.byType(OtpCodeField),
        matching: find.byType(TextField),
      );
      FocusNode? node(int index) =>
          tester.widget<TextField>(boxes.at(index)).focusNode;
      await tester.enterText(boxes.at(0), '4');
      await tester.pump();
      expect(node(1)?.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(node(0)?.hasFocus, isTrue);
      expect(tester.widget<TextField>(boxes.at(0)).controller?.text, isEmpty);
    });

    testWidgets('an incomplete code is not sent', (tester) async {
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.otp,
        initialExtra: args,
      );
      await tester.tap(find.text('Verify and sign in'));
      await tester.pump();
      expect(find.text('Enter all 6 digits of the code.'), findsOneWidget);
      expect(repository.verifications, isEmpty);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a new number continues to registration with the token', (
      tester,
    ) async {
      repository.onVerifyLoginOtp = (phone, challenge, _) async =>
          OtpRegistrationRequired(
            phone: phone,
            challengeId: challenge,
            registrationToken: '1234567890abcdefABCDEF1234',
          );
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.otp,
        initialExtra: args,
      );
      final boxes = find.descendant(
        of: find.byType(OtpCodeField),
        matching: find.byType(TextField),
      );
      await tester.enterText(boxes.first, '123456');
      await tester.tap(find.text('Verify and sign in'));
      await tester.pumpAndSettle();
      expect(find.text('register:1234567890abcdefABCDEF1234'), findsOneWidget);
    });

    testWidgets('a wrong code shows the server message under the boxes', (
      tester,
    ) async {
      repository.onVerifyLoginOtp = (_, _, _) async => throw const Failure(
        FailureKind.validation,
        fieldErrors: {
          'otp': ['The code is not valid.'],
        },
      );
      await pumpRouter(
        tester,
        providers: _gate(repository),
        routes: _routes(repository),
        initial: AppRoutes.otp,
        initialExtra: args,
      );
      final boxes = find.descendant(
        of: find.byType(OtpCodeField),
        matching: find.byType(TextField),
      );
      await tester.enterText(boxes.first, '000000');
      await tester.tap(find.text('Verify and sign in'));
      await tester.pumpAndSettle();
      expect(find.text('The code is not valid.'), findsOneWidget);
    });
  });

  test('the mobile formatter keeps 10 digits and drops +91', () {
    final formatter = IndianMobileInputFormatter();
    TextEditingValue format(String text) => formatter.formatEditUpdate(
      TextEditingValue.empty,
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
    expect(format('+91 98765 43210').text, '9876543210');
    expect(format('98765432109999').text, '9876543210');
    expect(format('98a76').text, '9876');
  });
}
