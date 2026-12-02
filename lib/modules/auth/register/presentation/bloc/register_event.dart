import 'package:equatable/equatable.dart';

sealed class RegisterEvent extends Equatable {
  const RegisterEvent();

  @override
  List<Object?> get props => [];
}

/// Create the account with what the member entered.
final class RegisterSubmitted extends RegisterEvent {
  const RegisterSubmitted({
    required this.name,
    required this.city,
    required this.accountType,
    required this.adultConsent,
    required this.notificationsEnabled,
  });

  final String name;
  final String city;

  /// `boy` or `girl`.
  final String accountType;
  final bool adultConsent;
  final bool notificationsEnabled;

  @override
  List<Object?> get props => [
    name,
    city,
    accountType,
    adultConsent,
    notificationsEnabled,
  ];
}

/// The member edited [field]; its server error no longer applies.
final class RegisterFieldEdited extends RegisterEvent {
  const RegisterFieldEdited(this.field);

  final String field;

  @override
  List<Object?> get props => [field];
}
