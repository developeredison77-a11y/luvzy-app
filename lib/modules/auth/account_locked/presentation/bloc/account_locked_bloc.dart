import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/call_lock_codes.dart';
import '../../../../../core/errors/failure.dart';
import '../../../../../core/lifecycle/app_lifecycle.dart';
import '../../../domain/usecases/refresh_session.dart';
import '../../../domain/usecases/sign_out.dart';
import 'account_locked_event.dart';
import 'account_locked_state.dart';

/// The lock pages (deactivated, verification removed): re-reads the account
/// now and then (the realtime `account` hint moves the member on at once;
/// this is the fallback) and signs out. The auth gate leaves the page as soon
/// as the lock is cleared.
class AccountLockedBloc extends Bloc<AccountLockedEvent, AccountLockedState> {
  AccountLockedBloc({
    required RefreshSession refreshSession,
    required SignOut signOut,
    DateTime Function()? clock,
    this.pollInterval = defaultPollInterval,
    AppLifecycle? lifecycle,
  }) : _lifecycle = lifecycle,
       _refreshSession = refreshSession,
       _signOut = signOut,
       _clock = clock ?? DateTime.now,
       super(const AccountLockedIdle()) {
    on<AccountLockedStarted>(_onStarted);
    on<AccountLockedCheckRequested>(_onCheckRequested);
    on<AccountLockedSignOutRequested>(_onSignOutRequested);
  }

  /// Same as the website's lock pages.
  static const defaultPollInterval = Duration(seconds: 15);

  final RefreshSession _refreshSession;
  final SignOut _signOut;
  final DateTime Function() _clock;
  final Duration pollInterval;
  final AppLifecycle? _lifecycle;
  StreamSubscription<bool>? _foreground;
  Timer? _timer;

  void _onStarted(
    AccountLockedStarted event,
    Emitter<AccountLockedState> emit,
  ) {
    _timer?.cancel();
    _timer = null;
    unawaited(_foreground?.cancel());
    final lifecycle = _lifecycle;
    if (lifecycle == null || lifecycle.isForeground) _startTimer();
    _foreground = lifecycle?.changes.listen(_onForegroundChanged);
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      pollInterval,
      (_) => add(const AccountLockedCheckRequested(manual: false)),
    );
  }

  /// No polling in the background: the timer pauses, and coming back reads
  /// once at once and starts it again.
  void _onForegroundChanged(bool foreground) {
    if (isClosed || state is AccountLockedSigningOut) return;
    if (foreground) {
      _startTimer();
      add(const AccountLockedCheckRequested(manual: false));
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _onCheckRequested(
    AccountLockedCheckRequested event,
    Emitter<AccountLockedState> emit,
  ) async {
    if (state is AccountLockedChecking || state is AccountLockedSigningOut) {
      return;
    }
    final last = state.lastChecked;
    emit(AccountLockedChecking(lastChecked: last));
    try {
      await _refreshSession();
      emit(AccountLockedIdle(lastChecked: _clock()));
    } on Object catch (error) {
      emit(
        event.manual
            ? AccountLockedCheckFailure(Failure.from(error), lastChecked: last)
            : AccountLockedIdle(lastChecked: last),
      );
    }
  }

  Future<void> _onSignOutRequested(
    AccountLockedSignOutRequested event,
    Emitter<AccountLockedState> emit,
  ) async {
    if (state is AccountLockedSigningOut) return;
    _timer?.cancel();
    final previous = state;
    emit(AccountLockedSigningOut(lastChecked: state.lastChecked));
    try {
      await _signOut();
    } on Failure catch (failure) {
      if (isClosed) return;
      if (failure.code == CallLockCodes.signOutInCall) {
        // A call is running: the call keeps the session. The page shows a
        // toast, goes back to how it was and polls again.
        emit(AccountLockedSignOutRefused(lastChecked: previous.lastChecked));
        // The old check error is not shown again after the refusal toast.
        emit(
          previous is AccountLockedCheckFailure
              ? AccountLockedIdle(lastChecked: previous.lastChecked)
              : previous,
        );
      } else {
        emit(previous);
      }
      _resumeTimer();
    }
  }

  void _resumeTimer() {
    final lifecycle = _lifecycle;
    if (lifecycle == null || lifecycle.isForeground) _startTimer();
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    unawaited(_foreground?.cancel());
    return super.close();
  }
}
