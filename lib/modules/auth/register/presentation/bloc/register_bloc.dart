import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/registration.dart';
import '../../../domain/usecases/register_account.dart';
import 'register_event.dart';
import 'register_state.dart';

/// Creates the account for a number verified on the OTP page.
class RegisterBloc extends Bloc<RegisterEvent, RegisterState> {
  RegisterBloc({
    required RegisterAccount registerAccount,
    required this.phone,
    required this.challengeId,
    required this.registrationToken,
  }) : _registerAccount = registerAccount,
       super(const RegisterInitial()) {
    on<RegisterSubmitted>(_onSubmitted);
    on<RegisterFieldEdited>(_onFieldEdited);
  }

  final RegisterAccount _registerAccount;

  /// E.164 phone number that was verified.
  final String phone;
  final String challengeId;
  final String registrationToken;

  Future<void> _onSubmitted(
    RegisterSubmitted event,
    Emitter<RegisterState> emit,
  ) async {
    if (state is RegisterSubmitting || state is RegisterSuccess) return;
    emit(const RegisterSubmitting());
    try {
      await _registerAccount(
        Registration(
          phone: phone,
          challengeId: challengeId,
          registrationToken: registrationToken,
          name: event.name,
          city: event.city,
          accountType: event.accountType,
          dateOfBirth: event.dateOfBirth,
          adultConsent: event.adultConsent,
          termsAccepted: event.termsAccepted,
          notificationsEnabled: event.notificationsEnabled,
          referralCode: event.referralCode,
        ),
      );
      emit(const RegisterSuccess());
    } on Object catch (error) {
      final failure = Failure.from(error);
      emit(RegisterFailure(failure, fieldErrors: failure.fieldErrors));
    }
  }

  void _onFieldEdited(RegisterFieldEdited event, Emitter<RegisterState> emit) {
    final current = state;
    if (current is! RegisterFailure ||
        !current.fieldErrors.containsKey(event.field)) {
      return;
    }
    emit(
      RegisterFailure(
        current.failure,
        fieldErrors: Map.of(current.fieldErrors)..remove(event.field),
      ),
    );
  }
}
