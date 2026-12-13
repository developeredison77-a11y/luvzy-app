import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_bloc.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_event.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_state.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/pages/deactivated_account_page.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/pages/unverified_account_page.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/gate/gate_redirect.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/router_harness.dart';

const _unverifiedHost = Account(
  id: 6,
  name: 'Riya Sen',
  role: Account.roleGirl,
  lock: AccountLock.unverified,
  hostTerms: HostTermsStatus(accepted: false, currentVersion: '2026-11-24'),
);

AccountLockedBloc _bloc(FakeAuthRepository repository) => AccountLockedBloc(
  refreshSession: RefreshSession(repository),
  signOut: SignOut(repository),
  clock: () => DateTime(2026, 12, 1, 9, 5),
);

Future<AuthGateBloc> _gateIn(
  FakeAuthRepository repository,
  Account account,
) async {
  repository.onRestore = () async => SessionRestored(account);
  final gate = gateFor(repository, HookLog());
  final resolved = gate.stream.first;
  gate.add(const AuthGateStarted());
  await resolved;
  return gate;
}

void main() {
  group('account locked bloc', () {
    test('checks every 15 seconds until signing out', () {
      fakeAsync((async) {
        final repository = FakeAuthRepository()
          ..onRefresh = () async => testDeactivatedBoy;
        final bloc = _bloc(repository)..add(const AccountLockedStarted());
        async.elapse(const Duration(seconds: 14));
        expect(repository.refreshCalls, 0);
        async.elapse(const Duration(seconds: 1));
        expect(repository.refreshCalls, 1);
        expect(
          bloc.state,
          AccountLockedIdle(lastChecked: DateTime(2026, 12, 1, 9, 5)),
        );
        bloc.add(const AccountLockedSignOutRequested());
        async.flushMicrotasks();
        expect(repository.signOutCalls, 1);
        async.elapse(const Duration(seconds: 60));
        expect(repository.refreshCalls, 1);
        bloc.close();
        repository.dispose();
        async.flushMicrotasks();
      });
    });

    test('a manual check that fails is reported; a timed one is not', () {
      fakeAsync((async) {
        final repository = FakeAuthRepository()
          ..onRefresh = () async => throw const Failure(FailureKind.network);
        final bloc = _bloc(repository);
        final states = <AccountLockedState>[];
        bloc.stream.listen(states.add);
        bloc.add(const AccountLockedCheckRequested());
        async.flushMicrotasks();
        bloc.add(const AccountLockedCheckRequested(manual: false));
        async.flushMicrotasks();
        expect(states, const [
          AccountLockedChecking(),
          AccountLockedCheckFailure(Failure(FailureKind.network)),
          AccountLockedChecking(),
          AccountLockedIdle(),
        ]);
        bloc.close();
        repository.dispose();
        async.flushMicrotasks();
      });
    });
  });

  group('lock pages', () {
    testWidgets('deactivated page: message, Contact us, links, sign out', (
      tester,
    ) async {
      final repository = FakeAuthRepository()
        ..onRefresh = () async => testDeactivatedBoy;
      final gate = (await tester.runAsync(
        () => _gateIn(repository, testDeactivatedBoy),
      ))!;
      await pumpRouter(
        tester,
        initial: AppRoutes.accountDeactivated,
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        routes: [
          GoRoute(
            path: AppRoutes.accountDeactivated,
            builder: (context, state) => BlocProvider(
              create: (_) => _bloc(repository),
              child: const DeactivatedAccountPage(),
            ),
          ),
          stubRoute(AppRoutes.newSupportRequest),
          stubRoute(AppRoutes.supportRequests),
        ],
      );
      expect(find.text('Your account has been deactivated'), findsOneWidget);
      expect(find.textContaining('Hi Kiran,'), findsOneWidget);
      expect(find.text('Account deactivated'), findsOneWidget);
      // Deletion and Host Terms are not offered to a deactivated account.
      expect(find.text('Delete account'), findsNothing);
      expect(find.text('Review the Host Terms'), findsNothing);

      await tester.ensureVisible(find.text('Check now'));
      await tester.tap(find.text('Check now'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(repository.refreshCalls, 1);
      expect(find.textContaining('Last checked at'), findsOneWidget);

      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.pump();
      expect(repository.signOutCalls, 1);

      await tester.ensureVisible(find.text('Contact us'));
      await tester.tap(find.text('Contact us'));
      await tester.pumpAndSettle();
      expect(find.text('stub:${AppRoutes.newSupportRequest}'), findsOneWidget);
      await tester.runAsync(() async {
        await gate.close();
        await repository.dispose();
      });
    });

    testWidgets('unverified page: delete account and Host Terms when due', (
      tester,
    ) async {
      final repository = FakeAuthRepository();
      final gate = (await tester.runAsync(
        () => _gateIn(repository, _unverifiedHost),
      ))!;
      await pumpRouter(
        tester,
        initial: AppRoutes.accountUnverified,
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        routes: [
          GoRoute(
            path: AppRoutes.accountUnverified,
            builder: (context, state) => BlocProvider(
              create: (_) => _bloc(repository),
              child: const UnverifiedAccountPage(),
            ),
          ),
          stubRoute(AppRoutes.hostTerms),
          stubRoute(AppRoutes.deleteAccount),
        ],
      );
      expect(find.text('Your account is no longer verified'), findsOneWidget);
      expect(find.text('Contact us'), findsOneWidget);
      expect(find.text('Accept the Host Terms'), findsOneWidget);
      await tester.ensureVisible(find.text('Delete account'));
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      expect(find.text('stub:${AppRoutes.deleteAccount}'), findsOneWidget);
      await tester.runAsync(() async {
        await gate.close();
        await repository.dispose();
      });
    });

    testWidgets('no toast on the lock pages; the lock clearing opens Home', (
      tester,
    ) async {
      final repository = FakeAuthRepository();
      final gate = (await tester.runAsync(
        () => _gateIn(repository, testDeactivatedBoy),
      ))!;
      final router = await pumpRouter(
        tester,
        initial: AppRoutes.accountDeactivated,
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        routes: [
          GoRoute(
            path: AppRoutes.accountDeactivated,
            redirect: (context, state) =>
                gateRedirect(gate.state, state.uri.path),
            builder: (context, state) => BlocProvider(
              create: (_) => _bloc(repository),
              child: const DeactivatedAccountPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) =>
                const Scaffold(body: Text('home-reached')),
          ),
        ],
      );
      expect(find.byType(SnackBar), findsNothing);

      // The backend clears the lock: realtime `account` hint, no toast.
      const cleared = Account(id: 4, name: 'Kiran Das', role: Account.roleBoy);
      repository.onRefresh = () async => cleared;
      await tester.runAsync(() async {
        repository.accountChanged();
        await settle();
      });
      expect(gate.state, const AuthGateActive(account: cleared));
      router.refresh();
      await tester.pumpAndSettle();
      expect(find.text('home-reached'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      await tester.runAsync(() async {
        await gate.close();
        await repository.dispose();
      });
    });
  });
}
