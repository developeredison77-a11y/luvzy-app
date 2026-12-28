import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/lifecycle/call_activity.dart';
import '../../../../auth/domain/entities/account.dart';
import '../../../../auth/domain/entities/session_change.dart';
import '../../../../auth/domain/usecases/refresh_session.dart';
import '../../../../auth/domain/usecases/watch_session.dart';
import '../../../domain/usecases/accept_member_terms.dart';
import 'member_terms_event.dart';
import 'member_terms_state.dart';

/// Decides when the member is asked to accept the current Terms and
/// Community Guidelines: when the account says so (on app open), and again
/// when the server refuses an action. Never during a call, and never accepts
/// by itself. App-scoped.
class MemberTermsBloc extends Bloc<MemberTermsEvent, MemberTermsState> {
  MemberTermsBloc({
    required AcceptMemberTerms acceptTerms,
    required RefreshSession refreshSession,
    required WatchSessionChanges watchSessionChanges,
    required CallActivity Function() callActivity,
  }) : _acceptTerms = acceptTerms,
       _refreshSession = refreshSession,
       _resolveCallActivity = callActivity,
       super(const MemberTermsIdle()) {
    on<MemberTermsAccountChanged>(_onAccount);
    on<MemberTermsSignalled>(_onSignalled);
    on<MemberTermsCallChanged>((_, emit) => _evaluate(emit));
    on<MemberTermsAcceptRequested>(_onAccept);
    on<MemberTermsDismissed>(_onDismissed);
    _sessionSub = watchSessionChanges().listen((change) {
      if (change is SessionTermsRequired) add(const MemberTermsSignalled());
    });
  }

  /// The backend's 422 code for versions that are no longer current.
  static const outdatedCode = 'terms_outdated';

  final AcceptMemberTerms _acceptTerms;
  final RefreshSession _refreshSession;

  /// Resolved only once there is something to ask.
  final CallActivity Function() _resolveCallActivity;
  CallActivity? _callActivity;
  late final StreamSubscription<SessionChange> _sessionSub;
  StreamSubscription<bool>? _callSub;

  Account? _account;

  /// The account the choice below belongs to.
  int? _accountId;

  /// "Later" (or just accepted): not asked again until a refusal or a new
  /// session.
  bool _dismissed = false;
  int _request = 0;

  void _onAccount(
    MemberTermsAccountChanged event,
    Emitter<MemberTermsState> emit,
  ) {
    final account = event.account;
    if (event.signedOut || (account != null && account.id != _accountId)) {
      _dismissed = false;
      _accountId = account?.id;
    }
    _account = account;
    _evaluate(emit);
  }

  void _onSignalled(
    MemberTermsSignalled event,
    Emitter<MemberTermsState> emit,
  ) {
    _dismissed = false;
    switch (state) {
      case MemberTermsIdle():
        _evaluate(emit);
      case MemberTermsAccepting():
        break;
      case MemberTermsOpen(:final terms):
        emit(MemberTermsPrompting(terms, ++_request));
    }
  }

  void _evaluate(Emitter<MemberTermsState> emit) {
    final account = _account;
    final terms = account?.memberTerms;
    final current = state;
    if (terms == null || terms.accepted || _dismissed) {
      if (current is! MemberTermsIdle) emit(const MemberTermsIdle());
      return;
    }
    switch (current) {
      case MemberTermsIdle():
        if (_callInProgress()) return;
        emit(MemberTermsPrompting(terms, ++_request));
      case MemberTermsAccepting():
        break;
      case MemberTermsOpen():
        if (current.terms != terms) {
          emit(MemberTermsPrompting(terms, current.request));
        }
    }
  }

  /// Also starts watching, so the prompt follows the end of a call.
  bool _callInProgress() {
    final activity = _callActivity ??= _resolveCallActivity();
    _callSub ??= activity.changes.listen(
      (_) => add(const MemberTermsCallChanged()),
    );
    return activity.isInProgress;
  }

  Future<void> _onAccept(
    MemberTermsAcceptRequested event,
    Emitter<MemberTermsState> emit,
  ) async {
    final current = state;
    if (current is! MemberTermsOpen || current is MemberTermsAccepting) return;
    final terms = current.terms;
    final request = current.request;
    emit(MemberTermsAccepting(terms, request));
    try {
      await _acceptTerms(
        termsVersion: terms.termsVersion,
        guidelinesVersion: terms.guidelinesVersion,
      );
    } on Object catch (error) {
      final failure = Failure.from(error);
      if (failure.code != outdatedCode) {
        emit(MemberTermsAcceptFailure(terms, request, failure));
        return;
      }
      var latest = terms;
      try {
        latest = (await _refreshSession()).memberTerms ?? terms;
      } on Object {
        // Offline: keep what is shown.
      }
      emit(MemberTermsAcceptFailure(latest, request, failure, outdated: true));
      return;
    }
    _dismissed = true;
    emit(const MemberTermsIdle());
    try {
      await _refreshSession();
    } on Object {
      // The next account read catches up.
    }
  }

  void _onDismissed(
    MemberTermsDismissed event,
    Emitter<MemberTermsState> emit,
  ) {
    if (state is MemberTermsAccepting) return;
    _dismissed = true;
    emit(const MemberTermsIdle());
  }

  @override
  Future<void> close() async {
    await _sessionSub.cancel();
    await _callSub?.cancel();
    return super.close();
  }
}
