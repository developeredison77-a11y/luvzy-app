import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/validation/validators.dart';

sealed class AgeGateState extends Equatable {
  const AgeGateState();

  /// Set once the server says the team is reviewing the date of birth: the
  /// member cannot enter one any more.
  Failure? get review => null;

  @override
  List<Object?> get props => [];
}

final class AgeGateIdle extends AgeGateState {
  const AgeGateIdle();
}

/// The date is being saved, or was saved and the gate is about to move on.
final class AgeGateSaving extends AgeGateState {
  const AgeGateSaving();
}

/// The date was refused here ([dateError]) or by the server ([failure]).
final class AgeGateFailure extends AgeGateState {
  const AgeGateFailure({this.dateError, this.failure});

  final DateOfBirthError? dateError;
  final Failure? failure;

  @override
  List<Object?> get props => [dateError, failure];
}

/// The team is reviewing the date of birth ([review] has the server's words).
final class AgeGateUnderReview extends AgeGateState {
  const AgeGateUnderReview(this.review);

  @override
  final Failure review;

  @override
  List<Object?> get props => [review];
}

final class AgeGateSigningOut extends AgeGateState {
  const AgeGateSigningOut({this.review});

  @override
  final Failure? review;

  @override
  List<Object?> get props => [review];
}

/// Sign out was refused because a call is running.
final class AgeGateSignOutRefused extends AgeGateState {
  const AgeGateSignOutRefused({this.review});

  @override
  final Failure? review;

  @override
  List<Object?> get props => [review];
}
