import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/register_account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/request_otp.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/login/presentation/bloc/login_bloc.dart';
import 'package:luvzy_app/modules/auth/login/presentation/pages/login_page.dart';
import 'package:luvzy_app/modules/auth/register/presentation/bloc/register_bloc.dart';
import 'package:luvzy_app/modules/auth/register/presentation/pages/register_page.dart';
import 'package:luvzy_app/modules/auth/setup/presentation/bloc/setup_bloc.dart';
import 'package:luvzy_app/modules/auth/setup/presentation/pages/setup_page.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/fake_phone_auth_service.dart';
import '../../fakes/auth/router_harness.dart';
import '../../helpers/field_error_finders.dart';

const _adultText =
    'I confirm I am 18 or older and accept the Terms and Privacy Policy.';

/// Ticks the Terms box when it is not ticked yet (Create account is off
/// until then).
Future<void> _acceptTerms(WidgetTester tester) async {
  final box = find.widgetWithText(
    CheckboxListTile,
    'I agree to the Terms of Service and Community Guidelines',
  );
  await tester.ensureVisible(box);
  if (!tester.widget<CheckboxListTile>(box).value!) {
    await tester.tap(box);
    await tester.pump();
  }
}

void main() {
  late FakeAuthRepository repository;

  setUp(() => repository = FakeAuthRepository());
  tearDown(() => repository.dispose());

  group('login (link) page', () {
    Future<void> pumpLink(WidgetTester tester) => pumpRouter(
      tester,
      providers: [
        BlocProvider<AuthGateBloc>(
          create: (_) => gateFor(repository, HookLog()),
        ),
      ],
      routes: [
        GoRoute(
          path: AppRoutes.phoneLink,
          builder: (context, state) => BlocProvider(
            create: (_) => LoginBloc(
              requestLoginOtp: RequestLoginOtp(repository),
              requestPhoneLinkOtp: RequestPhoneLinkOtp(repository),
              phoneAuth: FakePhoneAuthService(),
            ),
            child: const LoginPage(link: true),
          ),
        ),
      ],
      initial: AppRoutes.phoneLink,
    );

    testWidgets('client messages clear per field on the first keystroke', (
      tester,
    ) async {
      await pumpLink(tester);
      final email = find.widgetWithText(TextFormField, 'Email address');
      final password = find.widgetWithText(
        TextFormField,
        'Current account password',
      );
      final phone = find.widgetWithText(TextFormField, 'Mobile number');
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      expect(fieldErrorText(tester, email), isNotNull);
      expect(fieldErrorText(tester, password), isNotNull);
      expect(fieldErrorText(tester, phone), isNotNull);

      await tester.enterText(email, 'a');
      await tester.pump();
      expect(fieldErrorText(tester, email), isNull);
      expect(fieldErrorText(tester, password), isNotNull);
      expect(fieldErrorText(tester, phone), isNotNull);

      await tester.enterText(phone, '9');
      await tester.pump();
      expect(fieldErrorText(tester, phone), isNull);
      expect(fieldErrorText(tester, password), isNotNull);

      // A new submit checks every field again.
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      expect(fieldErrorText(tester, phone), isNotNull);
      expect(fieldErrorText(tester, email), isNull);
    });

    testWidgets('server messages clear per field when edited', (tester) async {
      repository.onRequestPhoneLinkOtp = (_, _, _) async => throw const Failure(
        FailureKind.validation,
        fieldErrors: {
          'email': ['Email is wrong.'],
          'password': ['Password is wrong.'],
        },
      );
      await pumpLink(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'asha@example.com');
      await tester.enterText(fields.at(1), 'secret');
      await tester.enterText(fields.at(2), '9876543210');
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      expect(find.text('Email is wrong.'), findsOneWidget);
      expect(find.text('Password is wrong.'), findsOneWidget);

      await tester.enterText(fields.at(0), 'asha@example.co');
      await tester.pump();
      expect(find.text('Email is wrong.'), findsNothing);
      expect(fieldErrorText(tester, fields.at(0)), isNull);
      expect(find.text('Password is wrong.'), findsOneWidget);
    });
  });

  group('registration page', () {
    Future<void> pumpRegister(WidgetTester tester) => pumpRouter(
      tester,
      initial: AppRoutes.register,
      routes: [
        GoRoute(
          path: AppRoutes.register,
          builder: (context, state) => BlocProvider(
            create: (_) => RegisterBloc(
              registerAccount: RegisterAccount(repository),
              phone: '+919999999999',
              challengeId: 'c1',
              registrationToken: '1234567890abcdefABCDEF1234',
            ),
            child: const RegisterPage(phone: '+919999999999'),
          ),
        ),
        stubRoute(AppRoutes.terms),
        stubRoute(AppRoutes.privacy),
      ],
    );

    Future<void> pickBirthDate(WidgetTester tester) async {
      await tester.ensureVisible(find.byIcon(Icons.calendar_today_outlined));
      await tester.tap(find.byIcon(Icons.calendar_today_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    Future<void> tapCreate(WidgetTester tester) async {
      await _acceptTerms(tester);
      await tester.ensureVisible(find.text('Create account').last);
      await tester.tap(find.text('Create account').last);
      await tester.pumpAndSettle();
    }

    testWidgets('client messages clear on the first keystroke', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpRegister(tester);
      final name = find.widgetWithText(TextFormField, 'Full name');
      final city = find.widgetWithText(TextFormField, 'City');
      // The city starts at the default; clear it to see its client message.
      await tester.enterText(city, '');
      await tapCreate(tester);
      expect(fieldErrorText(tester, name), isNotNull);
      expect(fieldErrorText(tester, city), isNotNull);

      await tester.enterText(name, 'A');
      await tester.pump();
      expect(fieldErrorText(tester, name), isNull);
      expect(fieldErrorText(tester, city), isNotNull);

      await tester.enterText(city, 'K');
      await tester.pump();
      expect(fieldErrorText(tester, city), isNull);
    });

    testWidgets('server messages clear per field when edited', (tester) async {
      repository.onRegister = (_) async => throw const Failure(
        FailureKind.validation,
        fieldErrors: {
          'name': ['Name taken.'],
          'city': ['City unknown.'],
          'account_type': ['Pick a type.'],
          'adult_consent': ['Consent needed.'],
          'date_of_birth': ['Check your birth year.'],
        },
      );
      await pumpRegister(tester);
      final name = find.widgetWithText(TextFormField, 'Full name');
      final city = find.widgetWithText(TextFormField, 'City');
      await tester.enterText(name, 'Asha Rao');
      await tester.enterText(city, 'Kochi');
      await tester.tap(find.text('Girl'));
      await pickBirthDate(tester);
      await tester.tap(find.text(_adultText));
      await tester.pump();
      await tapCreate(tester);
      for (final message in [
        'Name taken.',
        'City unknown.',
        'Pick a type.',
        'Check your birth year.',
        'Consent needed.',
      ]) {
        expect(find.text(message), findsOneWidget);
      }

      await tester.enterText(name, 'Asha Ra');
      await tester.pump();
      expect(find.text('Name taken.'), findsNothing);
      expect(fieldErrorText(tester, name), isNull);
      expect(find.text('City unknown.'), findsOneWidget);

      await tester.enterText(city, 'Kochi2');
      await tester.pump();
      expect(find.text('City unknown.'), findsNothing);
      expect(fieldErrorText(tester, city), isNull);
      expect(find.text('Pick a type.'), findsOneWidget);

      await tester.ensureVisible(find.text('Boy'));
      await tester.tap(find.text('Boy'));
      await tester.pump();
      expect(find.text('Pick a type.'), findsNothing);
      expect(find.text('Consent needed.'), findsOneWidget);

      expect(find.text('Check your birth year.'), findsOneWidget);
      await pickBirthDate(tester);
      expect(find.text('Check your birth year.'), findsNothing);

      await tester.ensureVisible(find.text(_adultText));
      await tester.tap(find.text(_adultText));
      await tester.pump();
      expect(find.text('Consent needed.'), findsNothing);
    });
  });

  group('setup page', () {
    testWidgets('the date of birth from registration is prefilled', (
      tester,
    ) async {
      repository.onRefresh = () async => Account(
        id: 4,
        name: 'Asha Rao',
        role: Account.roleGirl,
        dateOfBirth: DateTime(1999, 4, 2),
      );
      await pumpRouter(
        tester,
        initial: AppRoutes.setup,
        routes: [
          GoRoute(
            path: AppRoutes.setup,
            builder: (context, state) => BlocProvider(
              create: (_) => SetupBloc(
                completeProfileSetup: CompleteProfileSetup(repository),
              ),
              child: SetupPage(
                getCurrentAccount: GetCurrentAccount(repository),
              ),
            ),
          ),
          stubRoute(AppRoutes.home),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Apr 2, 1999'), findsOneWidget);
      expect(find.text('Choose date'), findsNothing);
    });

    testWidgets('picking a date clears the date of birth message', (
      tester,
    ) async {
      repository.onCompleteSetup = (_) async => throw const Failure(
        FailureKind.validation,
        fieldErrors: {
          'date_of_birth': ['You must be 18.'],
        },
      );
      await pumpRouter(
        tester,
        initial: AppRoutes.setup,
        routes: [
          GoRoute(
            path: AppRoutes.setup,
            builder: (context, state) => BlocProvider(
              create: (_) => SetupBloc(
                completeProfileSetup: CompleteProfileSetup(repository),
              ),
              child: const SetupPage(),
            ),
          ),
          stubRoute(AppRoutes.home),
        ],
      );
      Future<void> pickDate() async {
        await tester.tap(find.byIcon(Icons.calendar_today_outlined));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }

      await pickDate();
      await tester.tap(find.text('Start discovering'));
      await tester.pumpAndSettle();
      expect(find.text('You must be 18.'), findsOneWidget);

      await pickDate();
      expect(find.text('You must be 18.'), findsNothing);
    });
  });
}
