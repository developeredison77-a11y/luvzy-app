import 'package:equatable/equatable.dart';

sealed class LoginEvent extends Equatable {
  const LoginEvent();

  @override
  List<Object?> get props => [];
}

/// Send a code to [phoneDigits] (10 digits). With [email] and [password]
/// the code links the number to an existing account.
final class LoginCodeRequested extends LoginEvent {
  const LoginCodeRequested({
    required this.phoneDigits,
    this.email,
    this.password,
  });

  final String phoneDigits;
  final String? email;
  final String? password;

  bool get isLink => email != null;

  @override
  List<Object?> get props => [phoneDigits, email, password];
}

/// The member edited [field]; its server error no longer applies.
final class LoginFieldEdited extends LoginEvent {
  const LoginFieldEdited(this.field);

  final String field;

  @override
  List<Object?> get props => [field];
}

/// Offer the device's own number once when the page opens.
final class LoginPhoneHintRequested extends LoginEvent {
  const LoginPhoneHintRequested();
}
