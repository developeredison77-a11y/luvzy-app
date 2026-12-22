// The lock pages (account locked, verification pending) re-read the account
// every 15 s as a fallback for the realtime hint. In the background the timer
// is paused; coming back reads once at once and starts the timer again.
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_bloc.dart';
import 'package:luvzy_app/modules/auth/account_locked/presentation/bloc/account_locked_event.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_bloc.dart';
import 'package:luvzy_app/modules/auth/verification_pending/presentation/bloc/verification_pending_event.dart';

import '../../fakes/auth/fake_auth_repository.dart';

/// One bloc under test, whichever of the two pages it belongs to.
class _Subject {
  _Subject({required this.start, required this.close, required this.signOut});

  final void Function() start;
  final Future<void> Function() close;
  final void Function() signOut;
}

typedef _Make =
    _Subject Function(FakeAuthRepository repository, AppLifecycle lifecycle);

_Subject _locked(FakeAuthRepository repository, AppLifecycle lifecycle) {
  final bloc = AccountLockedBloc(
    refreshSession: RefreshSession(repository),
    signOut: SignOut(repository),
    lifecycle: lifecycle,
  );
  return _Subject(
    start: () => bloc.add(const AccountLockedStarted()),
    close: bloc.close,
    signOut: () => bloc.add(const AccountLockedSignOutRequested()),
  );
}

_Subject _pending(FakeAuthRepository repository, AppLifecycle lifecycle) {
  final bloc = VerificationPendingBloc(
    refreshSession: RefreshSession(repository),
    signOut: SignOut(repository),
    lifecycle: lifecycle,
  );
  return _Subject(
    start: () => bloc.add(const VerificationPendingStarted()),
    close: bloc.close,
    signOut: () => bloc.add(const VerificationPendingSignOutRequested()),
  );
}

void main() {
  for (final (name, make) in <(String, _Make)>[
    ('account locked', _locked),
    ('verification pending', _pending),
  ]) {
    group(name, () {
      void run(
        void Function(
          FakeAsync async,
          FakeAuthRepository repository,
          AppLifecycle lifecycle,
          _Subject subject,
        )
        body,
      ) {
        fakeAsync((async) {
          final repository = FakeAuthRepository()
            ..onRefresh = () async => testDeactivatedBoy;
          final lifecycle = AppLifecycle();
          final subject = make(repository, lifecycle)..start();
          async.flushMicrotasks();
          body(async, repository, lifecycle, subject);
          subject.close();
          repository.dispose();
          lifecycle.dispose();
          async.flushMicrotasks();
        });
      }

      void background(FakeAsync async, AppLifecycle lifecycle) {
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.flushMicrotasks();
      }

      void foreground(FakeAsync async, AppLifecycle lifecycle) {
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.flushMicrotasks();
      }

      test('foreground: every 15 s as before', () {
        run((async, repository, lifecycle, subject) {
          async.elapse(const Duration(seconds: 14));
          expect(repository.refreshCalls, 0);
          async.elapse(const Duration(seconds: 1));
          expect(repository.refreshCalls, 1);
          async.elapse(const Duration(seconds: 30));
          expect(repository.refreshCalls, 3);
        });
      });

      test('no poll in the background', () {
        run((async, repository, lifecycle, subject) {
          background(async, lifecycle);
          async.elapse(const Duration(minutes: 10));
          expect(repository.refreshCalls, 0);
          expect(async.pendingTimers.length, 0, reason: 'the timer is paused');
        });
      });

      test('coming back polls once at once and restarts the timer', () {
        run((async, repository, lifecycle, subject) {
          background(async, lifecycle);
          async.elapse(const Duration(minutes: 1));
          foreground(async, lifecycle);
          expect(repository.refreshCalls, 1, reason: 'one poll on resume');
          async.elapse(const Duration(seconds: 14));
          expect(repository.refreshCalls, 1);
          async.elapse(const Duration(seconds: 1));
          expect(repository.refreshCalls, 2, reason: 'timer runs again');
          async.elapse(const Duration(seconds: 15));
          expect(repository.refreshCalls, 3);
        });
      });

      test('repeated switches never leave a second timer', () {
        run((async, repository, lifecycle, subject) {
          for (var i = 0; i < 5; i++) {
            background(async, lifecycle);
            foreground(async, lifecycle);
          }
          expect(repository.refreshCalls, 5, reason: 'one poll per resume');
          final before = repository.refreshCalls;
          async.elapse(const Duration(seconds: 15));
          expect(repository.refreshCalls, before + 1, reason: 'one timer');
          expect(async.pendingTimers.length, 1);
        });
      });

      test('a resume without a background in between does nothing', () {
        run((async, repository, lifecycle, subject) {
          foreground(async, lifecycle);
          foreground(async, lifecycle);
          expect(repository.refreshCalls, 0);
          async.elapse(const Duration(seconds: 15));
          expect(repository.refreshCalls, 1);
        });
      });

      test(
        'closing in the background is safe, and a late resume is ignored',
        () {
          fakeAsync((async) {
            final repository = FakeAuthRepository()
              ..onRefresh = () async => testDeactivatedBoy;
            final lifecycle = AppLifecycle();
            final subject = make(repository, lifecycle)..start();
            async.flushMicrotasks();
            background(async, lifecycle);
            subject.close();
            async.flushMicrotasks();
            foreground(async, lifecycle);
            async.elapse(const Duration(minutes: 2));
            expect(repository.refreshCalls, 0);
            expect(async.pendingTimers.length, 0);
            repository.dispose();
            lifecycle.dispose();
          });
        },
      );

      test('after sign-out a resume does not poll or restart the timer', () {
        run((async, repository, lifecycle, subject) {
          subject.signOut();
          async.flushMicrotasks();
          background(async, lifecycle);
          foreground(async, lifecycle);
          async.elapse(const Duration(minutes: 1));
          expect(repository.refreshCalls, 0);
        });
      });

      test(
        'started in the background: the first poll waits for the resume',
        () {
          fakeAsync((async) {
            final repository = FakeAuthRepository()
              ..onRefresh = () async => testDeactivatedBoy;
            final lifecycle = AppLifecycle(foreground: false);
            final subject = make(repository, lifecycle)..start();
            async.elapse(const Duration(minutes: 1));
            expect(repository.refreshCalls, 0);
            foreground(async, lifecycle);
            expect(repository.refreshCalls, 1);
            subject.close();
            repository.dispose();
            lifecycle.dispose();
            async.flushMicrotasks();
          });
        },
      );
    });
  }
}
