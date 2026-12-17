import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/phone/phone_auth_service.dart';
import '../../../domain/entities/otp.dart';
import '../../../domain/usecases/request_otp.dart';
import 'login_event.dart';
import 'login_state.dart';
import '../widgets/indian_mobile_input_formatter.dart';

/// Requests a sign-in code (phone) or a phone-link code (email, password,
/// phone).
class LoginBloc extends Bloc<LoginEvent, LoginState> {
  LoginBloc({
    required RequestLoginOtp requestLoginOtp,
    required RequestPhoneLinkOtp requestPhoneLinkOtp,
    required PhoneAuthService phoneAuth,
  }) : _requestLoginOtp = requestLoginOtp,
       _requestPhoneLinkOtp = requestPhoneLinkOtp,
       _phoneAuth = phoneAuth,
       super(const LoginInitial()) {
    on<LoginCodeRequested>(_onCodeRequested);
    on<LoginFieldEdited>(_onFieldEdited);
    on<LoginPhoneHintRequested>(_onPhoneHintRequested);
  }

  final RequestLoginOtp _requestLoginOtp;
  final RequestPhoneLinkOtp _requestPhoneLinkOtp;
  final PhoneAuthService _phoneAuth;
  bool _hintAsked = false;
  bool _phoneTyped = false;

  /// Asks Google's number picker once. A cancel, no number, a number that is
  /// not an Indian mobile or a member who already typed does nothing.
  Future<void> _onPhoneHintRequested(
    LoginPhoneHintRequested event,
    Emitter<LoginState> emit,
  ) async {
    if (_hintAsked) return;
    _hintAsked = true;
    final digits = IndianMobileInputFormatter.fromHint(
      await _phoneAuth.phoneHint(),
    );
    if (digits == null || _phoneTyped || state is! LoginInitial) return;
    emit(LoginPhoneHinted(digits));
  }

  Future<void> _onCodeRequested(
    LoginCodeRequested event,
    Emitter<LoginState> emit,
  ) async {
    if (state is LoginSubmitting) return;
    emit(const LoginSubmitting());
    // Google only sees SMS that arrive after this, and the server sends the
    // SMS while handling the request.
    final session = await _phoneAuth.start();
    try {
      final email = event.email;
      final challenge = email == null
          ? await _requestLoginOtp(event.phoneDigits)
          : await _requestPhoneLinkOtp(
              email: email,
              password: event.password ?? '',
              nationalDigits: event.phoneDigits,
            );
      // Closed mid-request: no OTP page will take the listen over.
      if (isClosed) {
        await _phoneAuth.stop(session);
        return;
      }
      emit(
        LoginCodeSent(
          challenge: challenge,
          phone: IndianPhone.e164(event.phoneDigits),
          isLink: event.isLink,
        ),
      );
    } on Object catch (error) {
      await _phoneAuth.stop(session);
      final failure = Failure.from(error);
      emit(LoginFailure(failure, fieldErrors: failure.fieldErrors));
    }
  }

  void _onFieldEdited(LoginFieldEdited event, Emitter<LoginState> emit) {
    if (event.field == 'phone') _phoneTyped = true;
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
