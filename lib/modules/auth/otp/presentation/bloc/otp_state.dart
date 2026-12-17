import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/otp.dart';

sealed class OtpState extends Equatable {
  const OtpState();

  @override
  List<Object?> get props => [];
}

final class OtpInitial extends OtpState {
  const OtpInitial();
}

/// [code] came from the SMS: the page fills the boxes and submits it.
final class OtpCodeReceived extends OtpState {
  const OtpCodeReceived(this.code);

  final String code;

  @override
  List<Object?> get props => [code];
}

/// The code is being checked.
final class OtpVerifying extends OtpState {
  const OtpVerifying();
}

/// Signed in; the auth gate moves the app on.
final class OtpSignedInState extends OtpState {
  const OtpSignedInState();
}

/// The number is new: continue on the registration page.
final class OtpRegistrationNeeded extends OtpState {
  const OtpRegistrationNeeded(this.registration);

  final OtpRegistrationRequired registration;

  @override
  List<Object?> get props => [registration];
}

/// The code was refused. [codeError] is the server's message for the `otp`
/// field (shown under the boxes), if any.
final class OtpFailure extends OtpState {
  const OtpFailure(this.failure, {this.codeError});

  final Failure failure;
  final String? codeError;

  @override
  List<Object?> get props => [failure, codeError];
}
