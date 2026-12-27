import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/call_lock_codes.dart';
import '../../../../../core/errors/failure.dart';
import '../../../../../core/lifecycle/app_lifecycle.dart';
import '../../../domain/usecases/refresh_session.dart';
import '../../../domain/usecases/sign_out.dart';
import 'verification_pending_event.dart';
import 'verification_pending_state.dart';

/// The waiting page: re-reads the account now and then (realtime moves her
/// on at once; this is the fallback) and signs out. The auth gate leaves the
/// page as soon as the account is verified.
class VerificationPendingBloc
    extends Bloc<VerificationPendingEvent, VerificationPendingState> {
  VerificationPendingBloc({
    required RefreshSession refreshSession,
    required SignOut signOut,
    DateTime Function()? clock,
    this.pollInterval = defaultPollInterval,
    AppLifecycle? lifecycle,
  }) : _lifecycle = lifecycle,
       _refreshSession = refreshSession,
       _signOut = signOut,
       _clock = clock ?? DateTime.now,
       super(const VerificationPendingIdle()) {
    on<VerificationPendingStarted>(_onStarted);
    on<VerificationPendingCheckRequested>(_onCheckRequested);
    on<VerificationPendingSignOutRequested>(_onSignOutRequested);
  }

  /// Same as the website's waiting page.
  static const defaultPollInterval = Duration(seconds: 15);

  final RefreshSession _refreshSession;
  final SignOut _signOut;
  final DateTime Function() _clock;
  final Duration pollInterval;
  final AppLifecycle? _lifecycle;
  StreamSubscription<bool>? _foreground;
  Timer? _timer;

  void _onStarted(
    VerificationPendingStarted event,
    Emitter<VerificationPendingState> emit,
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
      (_) => add(const VerificationPendingCheckRequested(manual: false)),
    );
  }

  /// No polling in the background: the timer pauses, and coming back reads
  /// once at once and starts it again.
  void _onForegroundChanged(bool foreground) {
    if (isClosed || state is VerificationPendingSigningOut) return;
    if (foreground) {
      _startTimer();
      add(const VerificationPendingCheckRequested(manual: false));
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _onCheckRequested(
    VerificationPendingCheckRequested event,
    Emitter<VerificationPendingState> emit,
  ) async {
    if (state is VerificationPendingChecking ||
        state is VerificationPendingSigningOut) {
      return;
    }
    final last = state.lastChecked;
    emit(VerificationPendingChecking(lastChecked: last));
    try {
      await _refreshSession();
      emit(VerificationPendingIdle(lastChecked: _clock()));
    } on Object catch (error) {
      emit(
        event.manual
            ? VerificationPendingCheckFailure(
                Failure.from(error),
                lastChecked: last,
              )
            : VerificationPendingIdle(lastChecked: last),
      );
    }
  }

  Future<void> _onSignOutRequested(
    VerificationPendingSignOutRequested event,
    Emitter<VerificationPendingState> emit,
  ) async {
    if (state is VerificationPendingSigningOut) return;
    _timer?.cancel();
    final previous = state;
    emit(VerificationPendingSigningOut(lastChecked: state.lastChecked));
    try {
      await _signOut();
    } on Failure catch (failure) {
      if (isClosed) return;
      if (failure.code == CallLockCodes.signOutInCall) {
        // A call is running: the call keeps the session. The page shows a
        // toast, goes back to how it was and polls again.
        emit(
          VerificationPendingSignOutRefused(lastChecked: previous.lastChecked),
        );
        // The old check error is not shown again after the refusal toast.
        emit(
          previous is VerificationPendingCheckFailure
              ? VerificationPendingIdle(lastChecked: previous.lastChecked)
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
