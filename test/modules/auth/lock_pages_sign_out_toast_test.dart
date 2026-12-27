// The lock pages show the "End your call first." toast when sign out is
// refused during a call, and stay usable (sign out button comes back).
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_bloc.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/pages/deactivated_account_page.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_bloc.dart';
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

void main() {
  const toast = 'End your call first.';

  Future<AuthGateBloc> gateIn(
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

  for (final (name, account, inCall) in <(String, Account, bool)>[
    ('account locked', testDeactivatedBoy, true),
    ('verification pending', _reviewedGirl, true),
  ]) {
    testWidgets('$name: refused sign out in a call shows the toast', (
      tester,
    ) async {
      final repository = FakeAuthRepository()..onRefresh = () async => account;
      final gate = (await tester.runAsync(() => gateIn(repository, account)))!;
      final locked = name == 'account locked';
      await pumpRouter(
        tester,
        initial: '/lock',
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        routes: [
          GoRoute(
            path: '/lock',
            builder: (context, state) => locked
                ? BlocProvider(
                    create: (_) => AccountLockedBloc(
                      refreshSession: RefreshSession(repository),
                      signOut: SignOut(
                        repository,
                        callInProgress: () => inCall,
                      ),
                    ),
                    child: const DeactivatedAccountPage(),
                  )
                : BlocProvider(
                    create: (_) => VerificationPendingBloc(
                      refreshSession: RefreshSession(repository),
                      signOut: SignOut(
                        repository,
                        callInProgress: () => inCall,
                      ),
                    ),
                    child: const VerificationPendingPage(),
                  ),
          ),
          stubRoute('/x'),
        ],
      );
      expect(find.text(toast), findsNothing);
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(toast), findsOneWidget);
      expect(repository.signOutCalls, 0);
      // The page is back to normal: sign out is offered again.
      expect(find.text('Sign out'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text(toast), findsNothing);
      await tester.runAsync(() async {
        await gate.close();
        await repository.dispose();
      });
    });
  }
}
