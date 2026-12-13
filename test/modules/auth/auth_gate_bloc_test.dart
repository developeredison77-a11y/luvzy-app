import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repository;
  late HookLog hooks;
  late AuthGateBloc gate;

  setUp(() {
    repository = FakeAuthRepository();
    hooks = HookLog();
    gate = gateFor(repository, hooks);
  });

  tearDown(() async {
    await gate.close();
    await repository.dispose();
  });

  Future<void> startWith(SessionRestore restore) async {
    repository.onRestore = () async => restore;
    final resolved = gate.stream.firstWhere((s) => s is! AuthGateChecking);
    gate.add(const AuthGateStarted());
    await resolved;
    await settle();
  }

  group('bootstrap', () {
    test('no token: signed out, no session hooks', () async {
      await startWith(const SessionNotFound());
      expect(gate.state, const AuthGateSignedOut());
      expect(hooks.started, isEmpty);
    });

    test('valid token: the account decides the gate', () async {
      await startWith(const SessionRestored(testPendingGirl));
      expect(gate.state, const AuthGateVerificationPending(testPendingGirl));
      expect(hooks.started, [
        const SessionContext(userId: 2, role: 'girl', isActive: false),
      ]);
    });

    test('a host who must accept the terms gets their version', () async {
      await startWith(const SessionRestored(testHostTermsGirl));
      expect(
        gate.state,
        const AuthGateHostTermsRequired(
          testHostTermsGirl,
          currentVersion: '2026-11-24',
        ),
      );
    });

    test('offline: the token is kept and the member continues', () async {
      await startWith(const SessionRestoredOffline());
      expect(gate.state, const AuthGateActive());
      expect(hooks.started, isEmpty);
    });

    test('an unexpected error at start counts as offline', () async {
      repository.onRestore = () async => throw StateError('boom');
      final resolved = gate.stream.firstWhere((s) => s is! AuthGateChecking);
      gate.add(const AuthGateStarted());
      expect(await resolved, const AuthGateActive());
    });

    test('rejected token: signed out with the server notice', () async {
      await startWith(
        const SessionRejected(notice: 'Your account is not active.'),
      );
      expect(
        gate.state,
        const AuthGateSignedOut(notice: 'Your account is not active.'),
      );
    });

    test('Started twice checks once', () async {
      var restores = 0;
      repository.onRestore = () async {
        restores++;
        return const SessionNotFound();
      };
      gate
        ..add(const AuthGateStarted())
        ..add(const AuthGateStarted());
      await settle();
      expect(restores, 1);
    });
  });

  group('session changes', () {
    test('sign-in enters the account gate and starts the session', () async {
      await startWith(const SessionNotFound());
      repository.emit(const SessionSignedIn(testBoy));
      await settle();
      expect(gate.state, const AuthGateActive(account: testBoy));
      expect(hooks.started, [
        const SessionContext(userId: 1, role: 'boy', isActive: true),
      ]);
    });

    test('401 with a notice signs out once and ends the session', () async {
      await startWith(const SessionRestored(testBoy));
      repository
        ..emit(const SessionEnded(notice: 'Your account is not active.'))
        ..emit(const SessionEnded(notice: 'Your account is not active.'));
      await settle();
      expect(
        gate.state,
        const AuthGateSignedOut(notice: 'Your account is not active.'),
      );
      expect(hooks.ended, 1);
    });

    test('401 without a notice signs out quietly', () async {
      await startWith(const SessionRestored(testBoy));
      repository.emit(const SessionEnded());
      await settle();
      expect(gate.state, const AuthGateSignedOut());
    });

    test('the notice is cleared once shown', () async {
      await startWith(const SessionRejected(notice: 'Closed.'));
      gate.add(const AuthGateNoticeShown());
      await settle();
      expect(gate.state, const AuthGateSignedOut());
    });

    test('403 verification_pending locks, then re-reads the account', () async {
      await startWith(const SessionRestored(testActiveGirl));
      final pending = Account(
        id: testActiveGirl.id,
        name: testActiveGirl.name,
        role: testActiveGirl.role,
        verificationPending: true,
        hostTerms: testActiveGirl.hostTerms,
      );
      repository.onRefresh = () async => pending;
      repository.emit(const SessionLocked(AccessLock.verificationPending));
      await settle();
      expect(gate.state, AuthGateVerificationPending(pending));
      expect(repository.refreshCalls, 1);
      expect(hooks.started.last.isActive, isFalse);
    });

    test('403 host_terms_required locks with the re-read version', () async {
      await startWith(const SessionRestored(testActiveGirl));
      const updated = Account(
        id: 3,
        name: 'Meera Nair',
        role: Account.roleGirl,
        hostTerms: HostTermsStatus(
          accepted: false,
          currentVersion: '2026-12-01',
          acceptedVersion: '2026-11-24',
        ),
      );
      repository.onRefresh = () async => updated;
      final states = <AuthGateState>[];
      final subscription = gate.stream.listen(states.add);
      repository.emit(const SessionLocked(AccessLock.hostTermsRequired));
      await settle();
      await subscription.cancel();
      expect(states, [
        // At once, with what is known…
        const AuthGateHostTermsRequired(
          testActiveGirl,
          currentVersion: '2026-11-24',
        ),
        // …then the exact version from the server.
        const AuthGateHostTermsRequired(updated, currentVersion: '2026-12-01'),
      ]);
    });

    test('403 account_deactivated locks, then the re-read keeps it', () async {
      await startWith(
        const SessionRestored(
          Account(id: 4, name: 'Kiran Das', role: Account.roleBoy),
        ),
      );
      repository.onRefresh = () async => testDeactivatedBoy;
      repository.emit(const SessionLocked(AccessLock.deactivated));
      await settle();
      expect(gate.state, const AuthGateDeactivated(testDeactivatedBoy));
      expect(repository.refreshCalls, 1);
      expect(hooks.started.last.isActive, isFalse);
    });

    test('403 account_unverified locks, then the re-read keeps it', () async {
      await startWith(
        const SessionRestored(
          Account(id: 5, name: 'Divya Menon', role: Account.roleGirl),
        ),
      );
      repository.onRefresh = () async => testUnverifiedGirl;
      repository.emit(const SessionLocked(AccessLock.unverified));
      await settle();
      expect(gate.state, const AuthGateVerificationRemoved(testUnverifiedGirl));
      expect(hooks.started.last.isActive, isFalse);
    });

    test('a lock while offline-started only re-reads the account', () async {
      await startWith(const SessionRestoredOffline());
      repository.onRefresh = () async => testPendingGirl;
      repository.emit(const SessionLocked(AccessLock.verificationPending));
      await settle();
      expect(gate.state, const AuthGateVerificationPending(testPendingGirl));
    });

    test('a lock while signed out is ignored', () async {
      await startWith(const SessionNotFound());
      repository.emit(const SessionLocked(AccessLock.hostTermsRequired));
      await settle();
      expect(gate.state, const AuthGateSignedOut());
      expect(repository.refreshCalls, 0);
    });

    test('accepting the Host Terms: the re-read releases her', () async {
      await startWith(const SessionRestored(testHostTermsGirl));
      repository.emit(const SessionAccountUpdated(testActiveGirl));
      await settle();
      expect(gate.state, const AuthGateActive(account: testActiveGirl));
      expect(hooks.started, [
        const SessionContext(userId: 3, role: 'girl', isActive: false),
        const SessionContext(userId: 3, role: 'girl', isActive: true),
      ]);
    });

    test('a re-read after sign-out or for another member is ignored', () async {
      await startWith(const SessionRestored(testBoy));
      repository.emit(const SessionAccountUpdated(testActiveGirl));
      await settle();
      expect(gate.state, const AuthGateActive(account: testBoy));

      repository.emit(const SessionEnded());
      await settle();
      repository.emit(const SessionAccountUpdated(testBoy));
      await settle();
      expect(gate.state, const AuthGateSignedOut());
    });

    test('the same account again does not restart the session', () async {
      await startWith(const SessionRestored(testBoy));
      repository.emit(const SessionAccountUpdated(testBoy));
      await settle();
      expect(hooks.started, hasLength(1));
    });
  });

  group('refresh', () {
    test('a server account change re-reads the account', () async {
      await startWith(const SessionRestored(testPendingGirl));
      const verified = Account(
        id: 2,
        name: 'Ananya Rao',
        role: Account.roleGirl,
        hostTerms: HostTermsStatus(
          accepted: true,
          currentVersion: '2026-11-24',
        ),
      );
      repository.onRefresh = () async => verified;
      repository.accountChanged();
      await settle();
      expect(gate.state, const AuthGateActive(account: verified));
    });

    test(
      'a restored lock session opens the lock page, no active hooks',
      () async {
        await startWith(const SessionRestored(testDeactivatedBoy));
        expect(gate.state, const AuthGateDeactivated(testDeactivatedBoy));
        expect(hooks.started.single.isActive, isFalse);
      },
    );

    test('sign-in into a lock session opens the matching page', () async {
      await startWith(const SessionNotFound());
      repository.emit(const SessionSignedIn(testUnverifiedGirl));
      await settle();
      expect(gate.state, const AuthGateVerificationRemoved(testUnverifiedGirl));
      expect(hooks.started.single.isActive, isFalse);
    });

    test(
      'the lock clears: realtime account hint moves her to active',
      () async {
        await startWith(const SessionRestored(testDeactivatedBoy));
        const cleared = Account(
          id: 4,
          name: 'Kiran Das',
          role: Account.roleBoy,
        );
        repository.onRefresh = () async => cleared;
        repository.accountChanged();
        await settle();
        expect(gate.state, const AuthGateActive(account: cleared));
        expect(hooks.started.last.isActive, isTrue);
      },
    );

    test('deactivated turns into unverified on the next read', () async {
      await startWith(const SessionRestored(testDeactivatedBoy));
      const unverified = Account(
        id: 4,
        name: 'Kiran Das',
        role: Account.roleBoy,
        lock: AccountLock.unverified,
      );
      repository.onRefresh = () async => unverified;
      gate.add(const AuthGateRefreshRequested());
      await settle();
      expect(gate.state, const AuthGateVerificationRemoved(unverified));
    });

    test('account changes while signed out are ignored', () async {
      await startWith(const SessionNotFound());
      repository.accountChanged();
      await settle();
      expect(repository.refreshCalls, 0);
    });

    test('a failed re-read keeps the gate', () async {
      await startWith(const SessionRestored(testPendingGirl));
      repository.onRefresh = () async =>
          throw const Failure(FailureKind.network);
      gate.add(const AuthGateRefreshRequested());
      await settle();
      expect(gate.state, const AuthGateVerificationPending(testPendingGirl));
    });
  });

  group('notice rule (old session_controller.dart _noticeFor)', () {
    test('a bare Laravel 401 is not announced', () {
      expect(SessionEnded.noticeFor(message: 'Unauthenticated.'), isNull);
    });

    test('a coded reason is announced as received', () {
      expect(
        SessionEnded.noticeFor(
          message: 'Unauthenticated.',
          code: 'account_inactive',
        ),
        'Unauthenticated.',
      );
      expect(
        SessionEnded.noticeFor(
          message: 'നിങ്ങളുടെ അക്കൗണ്ട് സജീവമല്ല.',
          code: 'account_inactive',
        ),
        'നിങ്ങളുടെ അക്കൗണ്ട് സജീവമല്ല.',
      );
    });

    test('an uncoded but specific message is announced', () {
      expect(
        SessionEnded.noticeFor(message: '  Your account is not active. '),
        'Your account is not active.',
      );
    });

    test('nothing to say: no notice', () {
      expect(SessionEnded.noticeFor(), isNull);
      expect(SessionEnded.noticeFor(message: '  ', code: 'x'), isNull);
    });
  });
}
