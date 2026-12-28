import 'package:equatable/equatable.dart';

sealed class AgeGateEvent extends Equatable {
  const AgeGateEvent();

  @override
  List<Object?> get props => [];
}

/// "Confirm and continue".
final class AgeGateDateSubmitted extends AgeGateEvent {
  const AgeGateDateSubmitted(this.dateOfBirth);

  final DateTime? dateOfBirth;

  @override
  List<Object?> get props => [dateOfBirth];
}

/// Another date was picked: the old error no longer applies.
final class AgeGateDateEdited extends AgeGateEvent {
  const AgeGateDateEdited();
}

final class AgeGateSignOutRequested extends AgeGateEvent {
  const AgeGateSignOutRequested();
}
