import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/lifecycle/call_activity.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/core/validation/validators.dart';
import 'package:luvzy_app/modules/auth/age_gate/presentation/bloc/age_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/age_gate/presentation/bloc/age_gate_event.dart';
import 'package:luvzy_app/modules/auth/age_gate/presentation/bloc/age_gate_state.dart';
import 'package:luvzy_app/modules/auth/age_gate/presentation/pages/age_restricted_page.dart';
import 'package:luvzy_app/modules/auth/age_gate/presentation/pages/confirm_date_of_birth_page.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/confirm_date_of_birth.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/restore_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/watch_session.dart';
import 'package:luvzy_app/modules/auth/gate/gate_redirect.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/router_harness.dart';

const _unconfirmed = Account(
  id: 1,
  name: 'Ravi Kumar',
  role: Account.roleBoy,
  ageCheck: AgeCheck.required,
);

const _underage = Account(
  id: 1,
  name: 'Ravi Kumar',
  role: Account.roleBoy,
  ageCheck: AgeCheck.restricted,
);

final _adult = DateTime(1995, 6, 15);

AgeGateBloc _bloc(FakeAuthRepository repository) => AgeGateBloc(
  confirmDateOfBirth: ConfirmDateOfBirth(repository),
  refreshSession: RefreshSession(repository),
  signOut: SignOut(repository),
);

Future<AuthGateBloc> _gateIn(
  FakeAuthRepository repository,
  Account account, {
  CallActivity? call,
}) async {
  repository.onRestore = () async => SessionRestored(account);
  final gate = AuthGateBloc(
    restoreSession: RestoreSession(repository),
    refreshSession: RefreshSession(repository),
    watchSessionChanges: WatchSessionChanges(repository),
    watchAccountChanges: WatchAccountChanges(repository),
    hooks: HookLog().hooks,
    callActivity: call == null ? null : () => call,
  );
  final resolved = gate.stream.first;
  gate.add(const AuthGateStarted());
  await resolved;
  return gate;
}

void main() {
  group('the gate', () {
    test('the account decides which age screen opens', () async {
      for (final (account, state) in const [
        (_unconfirmed, AuthGateDateOfBirthRequired(_unconfirmed)),
        (_underage, AuthGateAgeRestricted(_underage)),
      ]) {
        final repository = FakeAuthRepository();
        final gate = await _gateIn(repository, account);
        expect(gate.state, state);
        await gate.close();
        await repository.dispose();
      }
    });

    test('earlier gates come first, except an under-18 account', () {
      const pending = Account(
        id: 2,
        name: 'A',
        role: Account.roleGirl,
        verificationPending: true,
        ageCheck: AgeCheck.required,
      );
      const terms = Account(
        id: 3,
        name: 'M',
        role: Account.roleGirl,
        hostTerms: HostTermsStatus(accepted: false, currentVersion: 'v'),
        ageCheck: AgeCheck.required,
      );
      const underagePending = Account(
        id: 2,
        name: 'A',
        role: Account.roleGirl,
        verificationPending: true,
        ageCheck: AgeCheck.restricted,
      );
      expect(pending.gate, AccountGate.verificationPending);
      expect(terms.gate, AccountGate.dateOfBirthRequired);
      expect(underagePending.gate, AccountGate.ageRestricted);
    });

    test('a host without a date of birth never loops to Host Terms', () async {
      const host = Account(
        id: 3,
        name: 'M',
        role: Account.roleGirl,
        hostTerms: HostTermsStatus(accepted: false, currentVersion: 'v'),
        ageCheck: AgeCheck.required,
      );
      final repository = FakeAuthRepository();
      final gate = await _gateIn(repository, host);
      expect(gate.state, const AuthGateDateOfBirthRequired(host));
      expect(
        gateRedirect(gate.state, AppRoutes.hostTerms),
        AppRoutes.confirmDateOfBirth,
      );
      repository.emit(const SessionLocked(AccessLock.dateOfBirthRequired));
      await settle();
      expect(gate.state, const AuthGateDateOfBirthRequired(host));
      expect(repository.refreshCalls, 0);
      await gate.close();
      await repository.dispose();
    });

    test('a refused request locks an active member', () async {
      final repository = FakeAuthRepository();
      final gate = await _gateIn(repository, testBoy);
      repository.onRefresh = () async => _unconfirmed;
      repository.emit(const SessionLocked(AccessLock.dateOfBirthRequired));
      await settle();
      expect(gate.state, const AuthGateDateOfBirthRequired(_unconfirmed));
      repository.onRefresh = () async => testBoy;
      gate.add(const AuthGateRefreshRequested());
      await settle();
      expect(gate.state, const AuthGateActive(account: testBoy));
      await gate.close();
      await repository.dispose();
    });

    test('neither screen opens over a call; it opens when it ends', () async {
      var inCall = true;
      final trigger = StreamController<int>.broadcast();
      final call = CallActivity(
        inProgress: () => inCall,
        triggers: [trigger.stream],
        end: () {},
      );
      final repository = FakeAuthRepository();
      final gate = await _gateIn(repository, testBoy, call: call);
      repository.onRefresh = () async => _underage;
      repository.emit(const SessionLocked(AccessLock.ageRestricted));
      await settle();
      expect(gate.state, const AuthGateActive(account: testBoy));

      inCall = false;
      trigger.add(1);
      await settle();
      expect(gate.state, const AuthGateAgeRestricted(_underage));
      await gate.close();
      await trigger.close();
      await repository.dispose();
    });

    test('only support, deletion, documents and money pages stay open', () {
      for (final (state, own) in const [
        (
          AuthGateDateOfBirthRequired(_unconfirmed),
          AppRoutes.confirmDateOfBirth,
        ),
        (AuthGateAgeRestricted(_underage), AppRoutes.ageRestricted),
      ]) {
        for (final open in [
          own,
          AppRoutes.supportRequests,
          AppRoutes.newSupportRequest,
          AppRoutes.supportThreadFor('LZ-1'),
          AppRoutes.help,
          AppRoutes.deleteAccount,
          AppRoutes.terms,
          AppRoutes.privacy,
          AppRoutes.wallet,
          AppRoutes.earnings,
          AppRoutes.withdraw,
          AppRoutes.payoutAccount,
        ]) {
          expect(gateRedirect(state, open), isNull, reason: open);
        }
        for (final closed in [
          AppRoutes.home,
          AppRoutes.chats,
          AppRoutes.liveCall,
          AppRoutes.hostPlans,
          AppRoutes.memberTerms,
        ]) {
          expect(gateRedirect(state, closed), own, reason: closed);
        }
        expect(
          gateRedirect(const AuthGateActive(account: testBoy), own),
          AppRoutes.home,
        );
      }
    });
  });

  group('AgeGateBloc', () {
    test('refuses an under-18 or missing date without a request', () async {
      final repository = FakeAuthRepository();
      final bloc = _bloc(repository);
      final today = DateTime.now();
      bloc.add(AgeGateDateSubmitted(DateTime(today.year - 17, 1, 1)));
      await settle();
      expect(
        bloc.state,
        const AgeGateFailure(dateError: DateOfBirthError.tooYoung),
      );
      bloc.add(const AgeGateDateSubmitted(null));
      await settle();
      expect(
        bloc.state,
        const AgeGateFailure(dateError: DateOfBirthError.required),
      );
      expect(repository.confirmedDates, isEmpty);
      await bloc.close();
      await repository.dispose();
    });

    test('saves, then reads the account again', () async {
      final repository = FakeAuthRepository()..onRefresh = () async => testBoy;
      final bloc = _bloc(repository)..add(AgeGateDateSubmitted(_adult));
      await settle();
      expect(repository.confirmedDates, [_adult]);
      expect(repository.refreshCalls, 1);
      expect(bloc.state, const AgeGateIdle());
      await bloc.close();
      await repository.dispose();
    });

    test('an already saved date just reads the account', () async {
      final repository = FakeAuthRepository()
        ..onRefresh = (() async => testBoy)
        ..onConfirmDateOfBirth = (_) async => throw const Failure(
          FailureKind.conflict,
          code: AgeGateBloc.alreadySetCode,
        );
      final bloc = _bloc(repository)..add(AgeGateDateSubmitted(_adult));
      await settle();
      expect(repository.refreshCalls, 1);
      expect(bloc.state, const AgeGateIdle());
      await bloc.close();
      await repository.dispose();
    });
  });

  group('pages', () {
    Future<void> open(
      WidgetTester tester,
      FakeAuthRepository repository,
      Widget page, {
      Account account = _unconfirmed,
    }) async {
      final gate = await _gateIn(repository, account);
      addTearDown(gate.close);
      tester.view
        ..physicalSize = const Size(800, 1800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpRouter(
        tester,
        initial: AppRoutes.confirmDateOfBirth,
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        routes: [
          GoRoute(
            path: AppRoutes.confirmDateOfBirth,
            builder: (context, state) =>
                BlocProvider(create: (_) => _bloc(repository), child: page),
          ),
          stubRoute(AppRoutes.supportRequests),
          stubRoute(AppRoutes.deleteAccount),
          stubRoute(AppRoutes.wallet),
          stubRoute(AppRoutes.earnings),
        ],
      );
    }

    Future<void> pickAndSubmit(WidgetTester tester) async {
      await tester.tap(find.text(appText.authSetupDobChoose));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(appText.ageGateConfirmAction));
      await tester.pumpAndSettle();
    }

    testWidgets('the date screen shows the server error and has no Later', (
      tester,
    ) async {
      final repository = FakeAuthRepository()
        ..onConfirmDateOfBirth = (_) async => throw const Failure(
          FailureKind.validation,
          fieldErrors: {
            'date_of_birth': ['Server says no.'],
          },
        );
      await open(tester, repository, const ConfirmDateOfBirthPage());
      expect(find.text(appText.legalMemberTermsLater), findsNothing);
      expect(find.text(appText.authSignOutButton), findsOneWidget);
      expect(find.text(appText.authPendingSupportTitle), findsOneWidget);
      expect(find.text(appText.authPendingDeleteTitle), findsOneWidget);
      await pickAndSubmit(tester);
      expect(find.text('Server says no.'), findsOneWidget);
      expect(repository.refreshCalls, 0);
    });

    testWidgets('a saved date reads the account so the gate moves on', (
      tester,
    ) async {
      final repository = FakeAuthRepository()..onRefresh = () async => testBoy;
      await open(tester, repository, const ConfirmDateOfBirthPage());
      await pickAndSubmit(tester);
      expect(repository.confirmedDates, hasLength(1));
      expect(repository.refreshCalls, 1);
    });

    testWidgets('a date under review replaces the form', (tester) async {
      final repository = FakeAuthRepository()
        ..onConfirmDateOfBirth = (_) async => throw const Failure(
          FailureKind.conflict,
          code: AgeGateBloc.underReviewCode,
          serverMessage: 'Your date of birth is being reviewed.',
        );
      await open(tester, repository, const ConfirmDateOfBirthPage());
      await pickAndSubmit(tester);
      expect(
        find.text('Your date of birth is being reviewed.'),
        findsOneWidget,
      );
      expect(find.text(appText.ageGateConfirmAction), findsNothing);
      expect(find.text(appText.authSetupDobChoose), findsNothing);
      expect(find.text(appText.authPendingSupportTitle), findsOneWidget);
      expect(find.text(appText.authPendingDeleteTitle), findsOneWidget);
      expect(find.text(appText.authSignOutButton), findsOneWidget);
      expect(repository.refreshCalls, 0);
    });

    testWidgets('a member can open the wallet, a host her earnings', (
      tester,
    ) async {
      const host = Account(
        id: 3,
        name: 'M',
        role: Account.roleGirl,
        ageCheck: AgeCheck.restricted,
      );
      for (final (account, label, route) in [
        (_underage, appText.walletScreenTitle, AppRoutes.wallet),
        (host, appText.commonNavEarnings, AppRoutes.earnings),
      ]) {
        await open(
          tester,
          FakeAuthRepository(),
          const AgeRestrictedPage(),
          account: account,
        );
        expect(
          find.text(appText.ageGateRestrictedHostNote),
          account.isGirl ? findsOneWidget : findsNothing,
        );
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.byKey(ValueKey(route)), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the under-18 lock only offers the ways out', (tester) async {
      final repository = FakeAuthRepository();
      await open(tester, repository, const AgeRestrictedPage());
      expect(find.text(appText.ageGateRestrictedTitle), findsOneWidget);
      expect(find.text(appText.ageGateConfirmAction), findsNothing);
      expect(find.text(appText.authPendingDeleteTitle), findsOneWidget);
      await tester.tap(find.text(appText.authSignOutButton));
      await tester.pumpAndSettle();
      expect(repository.signOutCalls, 1);
    });
  });
}
