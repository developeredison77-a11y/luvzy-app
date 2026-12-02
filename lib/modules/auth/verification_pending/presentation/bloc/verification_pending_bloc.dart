import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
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
  }) : _refreshSession = refreshSession,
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
  Timer? _timer;

  void _onStarted(
    VerificationPendingStarted event,
    Emitter<VerificationPendingState> emit,
  ) {
    _timer?.cancel();
    _timer = Timer.periodic(
      pollInterval,
      (_) => add(const VerificationPendingCheckRequested(manual: false)),
    );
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
    emit(VerificationPendingSigningOut(lastChecked: state.lastChecked));
    await _signOut();
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
