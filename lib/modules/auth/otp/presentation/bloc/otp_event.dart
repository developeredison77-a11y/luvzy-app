import 'package:equatable/equatable.dart';

sealed class OtpEvent extends Equatable {
  const OtpEvent();

  @override
  List<Object?> get props => [];
}

/// Check [code] (6 digits).
final class OtpSubmitted extends OtpEvent {
  const OtpSubmitted(this.code);

  final String code;

  @override
  List<Object?> get props => [code];
}

/// The member changed the code; its error no longer applies.
final class OtpCodeEdited extends OtpEvent {
  const OtpCodeEdited();
}
