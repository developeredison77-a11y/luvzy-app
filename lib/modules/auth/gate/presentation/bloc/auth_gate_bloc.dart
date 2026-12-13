import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/composition/session_hooks.dart';
import '../../../domain/entities/account.dart';
import '../../../domain/entities/session_change.dart';
import '../../../domain/usecases/refresh_session.dart';
import '../../../domain/usecases/restore_session.dart';
import '../../../domain/usecases/watch_session.dart';
import 'auth_gate_event.dart';
import 'auth_gate_state.dart';

/// The app's session and access gates. App-scoped (one instance, provided
/// above the router).
///
/// - Start: no token → signed out; valid token → the account's gate;
///   rejected token → signed out with the server's notice; server
///   unreachable → the token is kept and the member continues.
/// - Sign-in, account re-reads, 401s and gate 403s arrive from the auth
///   repository and are applied in order.
/// - Every change of the signed-in account's gate runs [SessionHooks]
///   (realtime, incoming-call polling); leaving the session ends them.
class AuthGateBloc extends Bloc<AuthGateEvent, AuthGateState> {
  AuthGateBloc({
    required RestoreSession restoreSession,
    required RefreshSession refreshSession,
    required WatchSessionChanges watchSessionChanges,
    required WatchAccountChanges watchAccountChanges,
    required SessionHooks hooks,
  }) : _restoreSession = restoreSession,
       _refreshSession = refreshSession,
       _watchSessionChanges = watchSessionChanges,
       _watchAccountChanges = watchAccountChanges,
       _hooks = hooks,
       super(const AuthGateChecking()) {
    on<AuthGateStarted>(_onStarted);
    on<AuthGateSessionChanged>(
      _onSessionChanged,
      // One change at a time, in arrival order.
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
    on<AuthGateRefreshRequested>(_onRefreshRequested);
    on<AuthGateNoticeShown>(_onNoticeShown);
  }

  final RestoreSession _restoreSession;
  final RefreshSession _refreshSession;
  final WatchSessionChanges _watchSessionChanges;
  final WatchAccountChanges _watchAccountChanges;
  final SessionHooks _hooks;

  StreamSubscription<SessionChange>? _changes;
  StreamSubscription<void>? _accountChanges;
  bool _started = false;

  /// The session the hooks were last started with.
  SessionContext? _session;

  /// Hooks run one after another, off the event handlers.
  Future<void> _hookQueue = Future.value();

  Future<void> _onStarted(
    AuthGateStarted event,
    Emitter<AuthGateState> emit,
  ) async {
    if (_started) return;
    _started = true;
    _changes = _watchSessionChanges().listen(
      (change) => add(AuthGateSessionChanged(change)),
    );
    _accountChanges = _watchAccountChanges().listen((_) {
      if (state.hasSession) add(const AuthGateRefreshRequested());
    });

    SessionRestore restore;
    try {
      restore = await _restoreSession();
    } on Object {
      restore = const SessionRestoredOffline();
    }
    // A sign-in or sign-out may already have happened meanwhile.
    if (state is! AuthGateChecking) return;
    switch (restore) {
      case SessionNotFound():
        emit(const AuthGateSignedOut());
      case SessionRejected(:final notice):
        emit(AuthGateSignedOut(notice: notice));
      case SessionRestoredOffline():
        emit(const AuthGateActive());
      case SessionRestored(:final account):
        _enter(account, emit);
    }
  }

  Future<void> _onSessionChanged(
    AuthGateSessionChanged event,
    Emitter<AuthGateState> emit,
  ) async {
    switch (event.change) {
      case SessionSignedIn(:final account):
        _enter(account, emit);
      case SessionAccountUpdated(:final account):
        final current = state.account;
        // Only a live session follows a re-read (a late answer after a
        // sign-out, or for another member, is ignored).
        if (!state.hasSession) return;
        if (current != null && current.id != account.id) return;
        _enter(account, emit);
      case SessionEnded(:final notice):
        // The start check reports its own rejection; several rejected
        // requests are announced once.
        if (!state.hasSession) return;
        emit(AuthGateSignedOut(notice: notice));
        _endSession();
      case SessionLocked(:final lock):
        await _lock(lock, emit);
    }
  }

  Future<void> _lock(AccessLock lock, Emitter<AuthGateState> emit) async {
    final account = state.account;
    if (!state.hasSession) return;
    if (account != null) {
      final next = switch (lock) {
        AccessLock.verificationPending => AuthGateVerificationPending(account),
        AccessLock.deactivated => AuthGateDeactivated(account),
        AccessLock.unverified => AuthGateVerificationRemoved(account),
        AccessLock.hostTermsRequired => AuthGateHostTermsRequired(
          account,
          currentVersion: account.hostTerms?.currentVersion ?? '',
        ),
      };
      // Already behind this gate: nothing new to learn.
      if (next.runtimeType == state.runtimeType) return;
      emit(next);
      _startSession(account, active: false);
    }
    // The re-read brings the exact gate and the Host Terms version.
    add(const AuthGateRefreshRequested());
  }

  Future<void> _onRefreshRequested(
    AuthGateRefreshRequested event,
    Emitter<AuthGateState> emit,
  ) async {
    if (!state.hasSession) return;
    try {
      // The answer arrives as SessionAccountUpdated.
      await _refreshSession();
    } on Object {
      // Offline or failing: keep the current gate. A 401 ends the session
      // through SessionEnded.
    }
  }

  void _onNoticeShown(AuthGateNoticeShown event, Emitter<AuthGateState> emit) {
    if (state case AuthGateSignedOut(notice: _?)) {
      emit(const AuthGateSignedOut());
    }
  }

  void _enter(Account account, Emitter<AuthGateState> emit) {
    emit(switch (account.gate) {
      AccountGate.active => AuthGateActive(account: account),
      AccountGate.deactivated => AuthGateDeactivated(account),
      AccountGate.unverified => AuthGateVerificationRemoved(account),
      AccountGate.verificationPending => AuthGateVerificationPending(account),
      AccountGate.hostTermsRequired => AuthGateHostTermsRequired(
        account,
        currentVersion: account.hostTerms?.currentVersion ?? '',
      ),
    });
    _startSession(account, active: account.gate == AccountGate.active);
  }

  void _startSession(Account account, {required bool active}) {
    final session = SessionContext(
      userId: account.id,
      role: account.role,
      isActive: active,
    );
    if (session == _session) return;
    _session = session;
    _hookQueue = _hookQueue.then((_) => _hooks.started(session));
  }

  void _endSession() {
    _session = null;
    _hookQueue = _hookQueue.then((_) => _hooks.ended());
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _accountChanges?.cancel();
    return super.close();
  }
}
