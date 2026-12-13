import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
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
  }) : _refreshSession = refreshSession,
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
  Timer? _timer;

  void _onStarted(
    AccountLockedStarted event,
    Emitter<AccountLockedState> emit,
  ) {
    _timer?.cancel();
    _timer = Timer.periodic(
      pollInterval,
      (_) => add(const AccountLockedCheckRequested(manual: false)),
    );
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
    emit(AccountLockedSigningOut(lastChecked: state.lastChecked));
    await _signOut();
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
