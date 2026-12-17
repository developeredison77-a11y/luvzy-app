import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/otp.dart';

sealed class LoginState extends Equatable {
  const LoginState();

  /// Server validation errors per field (`phone`, `email`, `password`).
  Map<String, List<String>> get fieldErrors => const {};

  @override
  List<Object?> get props => [];
}

final class LoginInitial extends LoginState {
  const LoginInitial();
}

/// The device offered its own number: [digits] are the 10 national digits to
/// put in the field. Never submitted on its own.
final class LoginPhoneHinted extends LoginState {
  const LoginPhoneHinted(this.digits);

  final String digits;

  @override
  List<Object?> get props => [digits];
}

/// The code is being requested.
final class LoginSubmitting extends LoginState {
  const LoginSubmitting();
}

/// A code was sent to [phone] (E.164); the OTP page comes next.
final class LoginCodeSent extends LoginState {
  const LoginCodeSent({
    required this.challenge,
    required this.phone,
    required this.isLink,
  });

  final OtpChallenge challenge;
  final String phone;
  final bool isLink;

  @override
  List<Object?> get props => [challenge, phone, isLink];
}

/// The request failed. [fieldErrors] starts as the server's and shrinks as
/// the member edits those fields.
final class LoginFailure extends LoginState {
  const LoginFailure(this.failure, {required this.fieldErrors});

  final Failure failure;

  @override
  final Map<String, List<String>> fieldErrors;

  @override
  List<Object?> get props => [failure, fieldErrors];
}
