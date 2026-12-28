import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/modules/auth/data/models/account_model.dart';
import 'package:luvzy_app/shared/widgets/gradient_button.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/register_account.dart';
import 'package:luvzy_app/modules/auth/register/presentation/bloc/register_bloc.dart';
import 'package:luvzy_app/modules/auth/register/presentation/pages/register_page.dart';

import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/router_harness.dart';
import '../../helpers/field_error_finders.dart';

const _adultText =
    'I confirm I am 18 or older and accept the Terms and Privacy Policy.';
const _termsText = 'I agree to the Terms of Service and Community Guidelines';
const _label = 'Referral code (optional)';

void main() {
  late FakeAuthRepository repository;

  setUp(() => repository = FakeAuthRepository());
  tearDown(() => repository.dispose());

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

  Future<void> fillAndCreate(WidgetTester tester) async {
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Asha Rao',
    );
    await tester.ensureVisible(find.byIcon(Icons.calendar_today_outlined));
    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(_adultText));
    await tester.tap(find.text(_adultText));
    await tester.pump();
    await tester.ensureVisible(find.text(_termsText));
    await tester.tap(find.text(_termsText));
    await tester.pump();
    await tester.ensureVisible(find.text('Create account').last);
    await tester.tap(find.text('Create account').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('the field shows for boys only and clears on girl', (
    tester,
  ) async {
    await pumpRegister(tester);
    expect(find.widgetWithText(TextFormField, _label), findsNothing);
    await tester.tap(find.text('Boy'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextFormField, _label);
    expect(field, findsOneWidget);
    await tester.enterText(field, 'abc 123');
    expect(
      tester.widget<TextField>(find.byType(TextField).at(2)).controller!.text,
      'ABC 123',
    );
    await tester.tap(find.text('Girl'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, _label), findsNothing);
    await tester.tap(find.text('Boy'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(2)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('Create account waits for the terms box, which is sent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpRegister(tester);
    final button = find.widgetWithText(GradientButton, 'Create account');
    expect(tester.widget<GradientButton>(button).onPressed, isNull);
    await fillAndCreate(tester);
    expect(repository.registrations.single.termsAccepted, isTrue);
    expect(
      AccountModel.registrationBody(
        repository.registrations.single,
      )['terms_accepted'],
      isTrue,
    );
  });

  testWidgets('a boy sends the trimmed uppercase code', (tester) async {
    await pumpRegister(tester);
    await tester.tap(find.text('Boy'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, _label),
      '  7k3m9qxd ',
    );
    await fillAndCreate(tester);
    expect(repository.registrations, hasLength(1));
    expect(repository.registrations.single.accountType, 'boy');
    expect(repository.registrations.single.referralCode, '7K3M9QXD');
  });

  testWidgets('an empty code and a girl send no code', (tester) async {
    await pumpRegister(tester);
    await tester.tap(find.text('Boy'));
    await tester.pumpAndSettle();
    await fillAndCreate(tester);
    expect(repository.registrations.single.referralCode, isNull);
  });

  testWidgets('a switch to girl after typing sends no code', (tester) async {
    await pumpRegister(tester);
    await tester.tap(find.text('Boy'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, _label),
      '7K3M9QXD',
    );
    await tester.tap(find.text('Girl'));
    await tester.pumpAndSettle();
    await fillAndCreate(tester);
    expect(repository.registrations.single.accountType, 'girl');
    expect(repository.registrations.single.referralCode, isNull);
  });

  testWidgets('a server error shows under the field and clears on edit', (
    tester,
  ) async {
    repository.onRegister = (_) async => throw const Failure(
      FailureKind.validation,
      fieldErrors: {
        'referral_code': ['This referral code can\'t be used.'],
      },
    );
    await pumpRegister(tester);
    await tester.tap(find.text('Boy'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextFormField, _label);
    await tester.enterText(field, 'BADCODE1');
    await fillAndCreate(tester);
    expect(find.text('This referral code can\'t be used.'), findsOneWidget);
    expect(fieldErrorText(tester, field), isNotNull);
    await tester.enterText(field, 'BADCODE2');
    await tester.pump();
    expect(find.text('This referral code can\'t be used.'), findsNothing);
  });
}
