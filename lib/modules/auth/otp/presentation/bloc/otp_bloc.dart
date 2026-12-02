import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/otp.dart';
import '../../../domain/usecases/verify_otp.dart';
import 'otp_event.dart';
import 'otp_state.dart';

/// Checks the one-time code for a sign-in or a phone link.
class OtpBloc extends Bloc<OtpEvent, OtpState> {
  OtpBloc({
    required VerifyLoginOtp verifyLoginOtp,
    required VerifyPhoneLinkOtp verifyPhoneLinkOtp,
    required this.phone,
    required this.challengeId,
    required this.link,
  }) : _verifyLoginOtp = verifyLoginOtp,
       _verifyPhoneLinkOtp = verifyPhoneLinkOtp,
       super(const OtpInitial()) {
    on<OtpSubmitted>(_onSubmitted);
    on<OtpCodeEdited>(_onCodeEdited);
  }

  static const codeLength = 6;

  final VerifyLoginOtp _verifyLoginOtp;
  final VerifyPhoneLinkOtp _verifyPhoneLinkOtp;

  /// E.164 phone number the code was sent to.
  final String phone;
  final String challengeId;

  /// Linking a number to an existing account instead of signing in.
  final bool link;

  Future<void> _onSubmitted(OtpSubmitted event, Emitter<OtpState> emit) async {
    final busy = state is OtpVerifying || state is OtpSignedInState;
    if (busy || event.code.length != codeLength) return;
    emit(const OtpVerifying());
    try {
      if (link) {
        await _verifyPhoneLinkOtp(
          phone: phone,
          challengeId: challengeId,
          otp: event.code,
        );
        emit(const OtpSignedInState());
        return;
      }
      final result = await _verifyLoginOtp(
        phone: phone,
        challengeId: challengeId,
        otp: event.code,
      );
      emit(switch (result) {
        OtpSignedIn() => const OtpSignedInState(),
        OtpRegistrationRequired() => OtpRegistrationNeeded(result),
      });
    } on Object catch (error) {
      final failure = Failure.from(error);
      emit(OtpFailure(failure, codeError: failure.fieldError('otp')));
    }
  }

  void _onCodeEdited(OtpCodeEdited event, Emitter<OtpState> emit) {
    final current = state;
    if (current is OtpFailure && current.codeError != null) {
      emit(OtpFailure(current.failure));
    }
  }
}
