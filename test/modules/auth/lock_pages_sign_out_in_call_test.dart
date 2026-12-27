// The lock pages (account locked, verification pending) never sign out during
// a call: the refusal is its own state (the page toasts), the page goes back
// to how it was and the poll runs again.
import 'package:fake_async/fake_async.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_bloc.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_event.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_state.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_bloc.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_event.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_state.dart';

import '../../fakes/auth/fake_auth_repository.dart';

class _Subject {
  _Subject({
    required this.bloc,
    required this.start,
    required this.signOut,
    required this.isRefused,
    required this.isSigningOut,
    required this.isIdle,
    required this.isFailure,
    required this.check,
  });

  final Bloc<Object?, Object?> bloc;
  final void Function() start;
  final void Function() signOut;
  final bool Function(Object? state) isRefused;
  final bool Function(Object? state) isSigningOut;
  final bool Function(Object? state) isIdle;
  final bool Function(Object? state) isFailure;
  final void Function() check;
}

typedef _Make = _Subject Function(FakeAuthRepository repository, bool inCall);

_Subject _locked(FakeAuthRepository repository, bool inCall) {
  final bloc = AccountLockedBloc(
    refreshSession: RefreshSession(repository),
    signOut: SignOut(repository, callInProgress: () => inCall),
  );
  return _Subject(
    bloc: bloc,
    start: () => bloc.add(const AccountLockedStarted()),
    signOut: () => bloc.add(const AccountLockedSignOutRequested()),
    isRefused: (s) => s is AccountLockedSignOutRefused,
    isSigningOut: (s) => s is AccountLockedSigningOut,
    isIdle: (s) => s is AccountLockedIdle,
    isFailure: (s) => s is AccountLockedCheckFailure,
    check: () => bloc.add(const AccountLockedCheckRequested()),
  );
}

_Subject _pending(FakeAuthRepository repository, bool inCall) {
  final bloc = VerificationPendingBloc(
    refreshSession: RefreshSession(repository),
    signOut: SignOut(repository, callInProgress: () => inCall),
  );
  return _Subject(
    bloc: bloc,
    start: () => bloc.add(const VerificationPendingStarted()),
    signOut: () => bloc.add(const VerificationPendingSignOutRequested()),
    isRefused: (s) => s is VerificationPendingSignOutRefused,
    isSigningOut: (s) => s is VerificationPendingSigningOut,
    isIdle: (s) => s is VerificationPendingIdle,
    isFailure: (s) => s is VerificationPendingCheckFailure,
    check: () => bloc.add(const VerificationPendingCheckRequested()),
  );
}

void main() {
  for (final (name, make) in <(String, _Make)>[
    ('account locked', _locked),
    ('verification pending', _pending),
  ]) {
    group('$name sign out', () {
      void run(
        bool inCall,
        void Function(
          FakeAsync async,
          FakeAuthRepository repository,
          _Subject subject,
          List<Object?> states,
        )
        body,
      ) {
        fakeAsync((async) {
          final repository = FakeAuthRepository()
            ..onRefresh = () async => testDeactivatedBoy;
          final subject = make(repository, inCall)..start();
          final states = <Object?>[];
          subject.bloc.stream.listen(states.add);
          async.flushMicrotasks();
          body(async, repository, subject, states);
          subject.bloc.close();
          repository.dispose();
          async.flushMicrotasks();
        });
      }

      test('a refusal during a call is its own state, then idle again', () {
        run(true, (async, repository, subject, states) {
          subject.signOut();
          async.flushMicrotasks();
          expect(repository.signOutCalls, 0);
          expect(states, hasLength(3));
          expect(subject.isSigningOut(states[0]), isTrue);
          expect(subject.isRefused(states[1]), isTrue);
          expect(subject.isIdle(states[2]), isTrue);
        });
      });

      test('the poll timer runs again after a refusal', () {
        run(true, (async, repository, subject, states) {
          async.elapse(const Duration(seconds: 15));
          expect(repository.refreshCalls, 1);
          subject.signOut();
          async.flushMicrotasks();
          async.elapse(const Duration(seconds: 14));
          expect(repository.refreshCalls, 1);
          async.elapse(const Duration(seconds: 1));
          expect(repository.refreshCalls, 2);
          async.elapse(const Duration(seconds: 15));
          expect(repository.refreshCalls, 3);
        });
      });

      test('a refusal after a failed check does not bring the error back', () {
        run(true, (async, repository, subject, states) {
          repository.onRefresh = () async =>
              throw const Failure(FailureKind.network);
          subject.check();
          async.flushMicrotasks();
          expect(subject.isFailure(states.last), isTrue);
          states.clear();
          subject.signOut();
          async.flushMicrotasks();
          expect(states, hasLength(3));
          expect(subject.isRefused(states[1]), isTrue);
          expect(subject.isIdle(states[2]), isTrue);
          expect(states.any(subject.isFailure), isFalse);
        });
      });

      test('the poll timer runs again after another sign-out failure', () {
        run(false, (async, repository, subject, states) {
          repository.onSignOut = () async =>
              throw const Failure(FailureKind.network);
          async.elapse(const Duration(seconds: 15));
          expect(repository.refreshCalls, 1);
          subject.signOut();
          async.flushMicrotasks();
          expect(repository.signOutCalls, 1);
          expect(subject.isSigningOut(states[states.length - 2]), isTrue);
          async.elapse(const Duration(seconds: 15));
          expect(repository.refreshCalls, 2);
        });
      });

      test('without a call it signs out and the poll stays stopped', () {
        run(false, (async, repository, subject, states) {
          subject.signOut();
          async.flushMicrotasks();
          expect(repository.signOutCalls, 1);
          expect(states, hasLength(1));
          expect(subject.isSigningOut(states.single), isTrue);
          async.elapse(const Duration(seconds: 60));
          expect(repository.refreshCalls, 0);
        });
      });
    });
  }
}
