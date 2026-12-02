import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/otp.dart';
import '../../../domain/usecases/request_otp.dart';
import 'login_event.dart';
import 'login_state.dart';

/// Requests a sign-in code (phone) or a phone-link code (email, password,
/// phone).
class LoginBloc extends Bloc<LoginEvent, LoginState> {
  LoginBloc({
    required RequestLoginOtp requestLoginOtp,
    required RequestPhoneLinkOtp requestPhoneLinkOtp,
  }) : _requestLoginOtp = requestLoginOtp,
       _requestPhoneLinkOtp = requestPhoneLinkOtp,
       super(const LoginInitial()) {
    on<LoginCodeRequested>(_onCodeRequested);
    on<LoginFieldEdited>(_onFieldEdited);
  }

  final RequestLoginOtp _requestLoginOtp;
  final RequestPhoneLinkOtp _requestPhoneLinkOtp;

  Future<void> _onCodeRequested(
    LoginCodeRequested event,
    Emitter<LoginState> emit,
  ) async {
    if (state is LoginSubmitting) return;
    emit(const LoginSubmitting());
    try {
      final email = event.email;
      final challenge = email == null
          ? await _requestLoginOtp(event.phoneDigits)
          : await _requestPhoneLinkOtp(
              email: email,
              password: event.password ?? '',
              nationalDigits: event.phoneDigits,
            );
      emit(
        LoginCodeSent(
          challenge: challenge,
          phone: IndianPhone.e164(event.phoneDigits),
          isLink: event.isLink,
        ),
      );
    } on Object catch (error) {
      final failure = Failure.from(error);
      emit(LoginFailure(failure, fieldErrors: failure.fieldErrors));
    }
  }

  void _onFieldEdited(LoginFieldEdited event, Emitter<LoginState> emit) {
    final current = state;
    if (current is! LoginFailure ||
        !current.fieldErrors.containsKey(event.field)) {
      return;
    }
    emit(
      LoginFailure(
        current.failure,
        fieldErrors: Map.of(current.fieldErrors)..remove(event.field),
      ),
    );
  }
}
