import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/validation/validators.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/widgets/date_of_birth_field.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/registration.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/register_account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/register/presentation/bloc/register_bloc.dart';
import 'package:luvzy_app/modules/auth/register/presentation/pages/register_page.dart';
import 'package:luvzy_app/modules/auth/setup/presentation/bloc/setup_bloc.dart';
import 'package:luvzy_app/modules/auth/setup/presentation/bloc/setup_event.dart';
import 'package:luvzy_app/modules/auth/setup/presentation/bloc/setup_state.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_bloc.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_event.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_state.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/pages/verification_pending_page.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/router_harness.dart';

const _reviewedGirl = Account(
  id: 2,
  name: 'Ananya Rao',
  role: Account.roleGirl,
  verificationPending: true,
  hostTerms: HostTermsStatus(accepted: true, currentVersion: '2026-11-24'),
);

const _args = RegisterArgs(
  phone: '+919999999999',
  challengeId: '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
  registrationToken: '1234567890abcdefABCDEF1234',
);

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
  group('registration page', () {
    late AuthStack stack;
    late List<SessionChange> changes;

    setUp(() {
      stack = AuthStack();
      changes = [];
      final subscription = stack.repository.sessionChanges.listen(changes.add);
      addTearDown(() async {
        await subscription.cancel();
        await stack.dispose();
      });
    });

    Future<void> pumpRegister(WidgetTester tester) => pumpRouter(
      tester,
      initial: AppRoutes.register,
      routes: [
        GoRoute(
          path: AppRoutes.register,
          builder: (context, state) => BlocProvider(
            create: (_) => RegisterBloc(
              registerAccount: RegisterAccount(stack.repository),
              phone: _args.phone,
              challengeId: _args.challengeId,
              registrationToken: _args.registrationToken,
            ),
            child: RegisterPage(phone: _args.phone),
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

    Future<void> fillAndSubmit(WidgetTester tester) async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Asha Rao',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'City'),
        'Kochi',
      );
      await tester.tap(find.text('Girl'));
      await pickBirthDate(tester);
      await tester.tap(
        find.text(
          'I confirm I am 18 or older and accept the Terms and Privacy Policy.',
        ),
      );
      await tester.pump();
      await _acceptTerms(tester);
      await tester.ensureVisible(find.text('Create account').last);
      await tester.tap(find.text('Create account').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Port of screens_test "registration sends a free-text city and the
    // account type".
    testWidgets('registration sends a free-text city and the account type', (
      tester,
    ) async {
      stack.adapter.reply('POST', '/auth/register', 201, {
        'token': 'tok',
        'user': userJson(
          id: 3,
          name: 'Asha Rao',
          city: 'Kochi',
          verification: 'pending',
        ),
      });
      await pumpRegister(tester);
      expect(find.widgetWithText(TextFormField, 'City'), findsOneWidget);
      expect(
        find.text('Mobile number verified: +91 9999999999'),
        findsOneWidget,
      );
      await tester.runAsync(() => fillAndSubmit(tester));
      await tester.pump();

      final body = stack.adapter.sent('POST', '/auth/register').single.json;
      expect(body['city'], 'Kochi');
      expect(body.containsKey('city_id'), isFalse);
      expect(body['account_type'], 'girl');
      expect(body['name'], 'Asha Rao');
      expect(body['adult_consent'], true);
      // The field starts on today - 18 years and the picker keeps it.
      final dob = AccountAge.latestBirthDate();
      String two(int n) => n.toString().padLeft(2, '0');
      expect(
        body['date_of_birth'],
        '${dob.year}-${two(dob.month)}-${two(dob.day)}',
      );
      expect(body['registration_token'], '1234567890abcdefABCDEF1234');
      expect(stack.tokens.token, 'tok');
      // The gate takes it from here (to the waiting page for her).
      expect(changes.single, isA<SessionSignedIn>());
    });

    testWidgets('Laravel 422 field errors show under their fields', (
      tester,
    ) async {
      stack.adapter.reply('POST', '/auth/register', 422, {
        'message': 'The name field must be at least 2 characters.',
        'errors': {
          'name': ['The name has already been taken.'],
          'adult_consent': ['You must confirm you are 18 or older.'],
          'date_of_birth': ['You must be at least 18 years old to join.'],
          'registration_token': ['The registration has expired.'],
        },
      });
      await pumpRegister(tester);
      await tester.runAsync(() => fillAndSubmit(tester));
      await tester.pumpAndSettle();
      expect(find.text('The name has already been taken.'), findsOneWidget);
      expect(
        find.text('You must confirm you are 18 or older.'),
        findsOneWidget,
      );
      expect(find.text('The registration has expired.'), findsOneWidget);
      expect(
        find.text('You must be at least 18 years old to join.'),
        findsOneWidget,
      );
      expect(stack.tokens.token, isNull);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Asha R',
      );
      await tester.pump();
      expect(find.text('The name has already been taken.'), findsNothing);
    });

    testWidgets('the date of birth starts on today - 18 years, with no error', (
      tester,
    ) async {
      await pumpRegister(tester);
      final field = tester.widget<DateOfBirthField>(
        find.byType(DateOfBirthField),
      );
      expect(field.value, AccountAge.latestBirthDate());
      expect(field.errorText, isNull);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Asha Rao',
      );
      await _acceptTerms(tester);
      await tester.ensureVisible(find.text('Create account').last);
      await tester.tap(find.text('Create account').last);
      await tester.pumpAndSettle();
      // The pre-filled date passes the 18+ check: no date message.
      expect(find.text('Please select your date of birth.'), findsNothing);
      expect(
        tester
            .widget<DateOfBirthField>(find.byType(DateOfBirthField))
            .errorText,
        isNull,
      );
    });

    testWidgets('an invalid name is caught before any request', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpRegister(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'A',
      );
      await _acceptTerms(tester);
      await tester.ensureVisible(find.text('Create account').last);
      await tester.tap(find.text('Create account').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Name must contain at least 2 characters.'),
        findsOneWidget,
      );
      // The city starts at Kochi, so only the name is reported.
      expect(find.text('Please enter your city.'), findsNothing);
      expect(stack.adapter.requests, isEmpty);
    });

    testWidgets('the city field starts at Kochi', (tester) async {
      await pumpRegister(tester);
      final city = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'City'),
      );
      expect(city.controller!.text, 'Kochi');
    });

    testWidgets('the consent links open the Terms and Privacy Policy', (
      tester,
    ) async {
      await pumpRegister(tester);
      await tester.ensureVisible(find.text('Read the Terms'));
      await tester.tap(find.text('Read the Terms'));
      await tester.pumpAndSettle();
      expect(find.text('stub:${AppRoutes.terms}'), findsOneWidget);
    });
  });

  group('setup', () {
    test('saves the details; failures are reported', () async {
      final repository = FakeAuthRepository();
      addTearDown(repository.dispose);
      final bloc = SetupBloc(
        completeProfileSetup: CompleteProfileSetup(repository),
      );
      addTearDown(bloc.close);
      final event = SetupSubmitted(
        dateOfBirth: DateTime(2000, 1, 9),
        bio: 'Hi',
        interests: const ['Music'],
      );
      bloc
        ..add(event)
        ..add(event);
      await expectLater(
        bloc.stream,
        emitsInOrder([const SetupSaving(), const SetupSaved()]),
      );
      expect(repository.setups, [
        ProfileSetup(
          dateOfBirth: DateTime(2000, 1, 9),
          bio: 'Hi',
          interests: const ['Music'],
        ),
      ]);

      const failure = Failure(
        FailureKind.validation,
        fieldErrors: {
          'date_of_birth': ['You must be 18.'],
        },
      );
      repository.onCompleteSetup = (_) async => throw failure;
      final failing = SetupBloc(
        completeProfileSetup: CompleteProfileSetup(repository),
      );
      addTearDown(failing.close);
      failing.add(event);
      await expectLater(
        failing.stream,
        emitsInOrder([const SetupSaving(), const SetupFailure(failure)]),
      );
      expect(failing.state is SetupFailure, isTrue);
      expect(
        (failing.state as SetupFailure).dateOfBirthError,
        'You must be 18.',
      );
    });
  });

  group('verification pending', () {
    VerificationPendingBloc pendingBloc(FakeAuthRepository repository) =>
        VerificationPendingBloc(
          refreshSession: RefreshSession(repository),
          signOut: SignOut(repository),
          clock: () => DateTime(2026, 12, 1, 9, 5),
        );

    test('checks every 15 seconds until signing out', () {
      fakeAsync((async) {
        final repository = FakeAuthRepository()
          ..onRefresh = () async => testPendingGirl;
        final bloc = pendingBloc(repository)
          ..add(const VerificationPendingStarted());
        async.elapse(const Duration(seconds: 14));
        expect(repository.refreshCalls, 0);
        async.elapse(const Duration(seconds: 1));
        expect(repository.refreshCalls, 1);
        expect(
          bloc.state,
          VerificationPendingIdle(lastChecked: DateTime(2026, 12, 1, 9, 5)),
        );
        async.elapse(const Duration(seconds: 30));
        expect(repository.refreshCalls, 3);

        bloc.add(const VerificationPendingSignOutRequested());
        async.flushMicrotasks();
        expect(repository.signOutCalls, 1);
        async.elapse(const Duration(seconds: 60));
        expect(repository.refreshCalls, 3);
        bloc.close();
        repository.dispose();
        async.flushMicrotasks();
      });
    });

    test('a manual check that fails is reported; a timed one is not', () {
      fakeAsync((async) {
        final answer = Completer<Account>();
        final repository = FakeAuthRepository()
          ..onRefresh = () => answer.future;
        final bloc = pendingBloc(repository);
        final states = <VerificationPendingState>[];
        bloc.stream.listen(states.add);
        bloc
          ..add(const VerificationPendingCheckRequested())
          ..add(const VerificationPendingCheckRequested());
        async.flushMicrotasks();
        // The second tap is ignored while checking.
        expect(repository.refreshCalls, 1);
        answer.completeError(const Failure(FailureKind.network));
        async.flushMicrotasks();
        expect(states, const [
          VerificationPendingChecking(),
          VerificationPendingCheckFailure(Failure(FailureKind.network)),
        ]);
        states.clear();
        repository.onRefresh = () async =>
            throw const Failure(FailureKind.network);
        bloc.add(const VerificationPendingCheckRequested(manual: false));
        async.flushMicrotasks();
        expect(states, const [
          VerificationPendingChecking(),
          VerificationPendingIdle(),
        ]);
        bloc.close();
        repository.dispose();
        async.flushMicrotasks();
      });
    });

    Future<AuthGateBloc> gateIn(
      FakeAuthRepository repository,
      SessionRestore restore,
    ) async {
      repository.onRestore = () async => restore;
      final gate = gateFor(repository, HookLog());
      final resolved = gate.stream.first;
      gate.add(const AuthGateStarted());
      await resolved;
      return gate;
    }

    testWidgets('the waiting page: status, check now, links, sign out', (
      tester,
    ) async {
      final repository = FakeAuthRepository()
        ..onRefresh = () async => _reviewedGirl;
      // Her Host Terms are already accepted: the review card shows.
      final reviewed = await tester.runAsync(
        () => gateIn(repository, const SessionRestored(_reviewedGirl)),
      );
      final gate = reviewed!;
      await pumpRouter(
        tester,
        initial: AppRoutes.verificationPending,
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        routes: [
          GoRoute(
            path: AppRoutes.verificationPending,
            builder: (context, state) => BlocProvider(
              create: (_) => pendingBloc(repository),
              child: const VerificationPendingPage(),
            ),
          ),
          stubRoute(AppRoutes.supportRequests),
          stubRoute(AppRoutes.deleteAccount),
        ],
      );
      expect(find.text('Your profile is being verified'), findsOneWidget);
      expect(find.textContaining('Hi Ananya,'), findsOneWidget);
      expect(find.text('Waiting for verification'), findsOneWidget);
      await tester.tap(find.text('Check now'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(repository.refreshCalls, 1);
      expect(find.textContaining('Last checked at'), findsOneWidget);

      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.pump();
      expect(repository.signOutCalls, 1);

      await tester.ensureVisible(find.text('Delete account'));
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      expect(find.text('stub:${AppRoutes.deleteAccount}'), findsOneWidget);
      await tester.runAsync(() async {
        await gate.close();
        await repository.dispose();
      });
    });

    testWidgets('Host Terms still due: the page leads to them', (tester) async {
      final repository = FakeAuthRepository();
      final gate = (await tester.runAsync(
        () => gateIn(repository, const SessionRestored(testPendingGirl)),
      ))!;
      await pumpRouter(
        tester,
        initial: AppRoutes.verificationPending,
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        routes: [
          GoRoute(
            path: AppRoutes.verificationPending,
            builder: (context, state) => BlocProvider(
              create: (_) => pendingBloc(repository),
              child: const VerificationPendingPage(),
            ),
          ),
          stubRoute(AppRoutes.hostTerms),
        ],
      );
      expect(find.text('Accept the Host Terms'), findsOneWidget);
      expect(find.text('Check now'), findsNothing);
      await tester.tap(find.text('Review the Host Terms'));
      await tester.pumpAndSettle();
      expect(find.text('stub:${AppRoutes.hostTerms}'), findsOneWidget);
      await tester.runAsync(() async {
        await gate.close();
        await repository.dispose();
      });
    });
  });
}
