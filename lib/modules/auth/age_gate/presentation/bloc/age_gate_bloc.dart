import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/call_lock_codes.dart';
import '../../../../../core/errors/failure.dart';
import '../../../../../core/validation/validators.dart';
import '../../../domain/usecases/confirm_date_of_birth.dart';
import '../../../domain/usecases/refresh_session.dart';
import '../../../domain/usecases/sign_out.dart';
import 'age_gate_event.dart';
import 'age_gate_state.dart';

/// The two 18+ screens: saves the date of birth, then reads the account again
/// so the auth gate moves on; and signs out.
class AgeGateBloc extends Bloc<AgeGateEvent, AgeGateState> {
  AgeGateBloc({
    required ConfirmDateOfBirth confirmDateOfBirth,
    required RefreshSession refreshSession,
    required SignOut signOut,
  }) : _confirmDateOfBirth = confirmDateOfBirth,
       _refreshSession = refreshSession,
       _signOut = signOut,
       super(const AgeGateIdle()) {
    on<AgeGateDateSubmitted>(_onSubmitted);
    on<AgeGateDateEdited>(_onEdited);
    on<AgeGateSignOutRequested>(_onSignOut);
  }

  /// The backend's 409 code: a confirmed date is already saved.
  static const alreadySetCode = 'date_of_birth_already_set';

  /// The backend's 409 code: the team holds the date for review.
  static const underReviewCode = 'date_of_birth_under_review';

  final ConfirmDateOfBirth _confirmDateOfBirth;
  final RefreshSession _refreshSession;
  final SignOut _signOut;

  bool get _busy => state is AgeGateSaving || state is AgeGateSigningOut;

  Future<void> _onSubmitted(
    AgeGateDateSubmitted event,
    Emitter<AgeGateState> emit,
  ) async {
    if (_busy || state.review != null) return;
    final date = event.dateOfBirth;
    final dateError = validateAdultDate(date);
    if (date == null || dateError != null) {
      emit(AgeGateFailure(dateError: dateError ?? DateOfBirthError.required));
      return;
    }
    emit(const AgeGateSaving());
    try {
      try {
        await _confirmDateOfBirth(date);
      } on Failure catch (failure) {
        // Saved elsewhere meanwhile: the account says what comes next.
        if (failure.code != alreadySetCode) rethrow;
      }
      // The gate follows the account and leaves this page.
      await _refreshSession();
      emit(const AgeGateIdle());
    } on Object catch (error) {
      final failure = Failure.from(error);
      emit(
        failure.code == underReviewCode
            ? AgeGateUnderReview(failure)
            : AgeGateFailure(failure: failure),
      );
    }
  }

  void _onEdited(AgeGateDateEdited event, Emitter<AgeGateState> emit) {
    if (state is AgeGateFailure) emit(const AgeGateIdle());
  }

  Future<void> _onSignOut(
    AgeGateSignOutRequested event,
    Emitter<AgeGateState> emit,
  ) async {
    if (_busy) return;
    final review = state.review;
    emit(AgeGateSigningOut(review: review));
    try {
      await _signOut();
    } on Failure catch (failure) {
      emit(
        failure.code == CallLockCodes.signOutInCall
            ? AgeGateSignOutRefused(review: review)
            : review != null
            ? AgeGateUnderReview(review)
            : const AgeGateIdle(),
      );
    }
  }
}
