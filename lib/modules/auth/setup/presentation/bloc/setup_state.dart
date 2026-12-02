import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';

sealed class SetupState extends Equatable {
  const SetupState();

  @override
  List<Object?> get props => [];
}

final class SetupInitial extends SetupState {
  const SetupInitial();
}

final class SetupSaving extends SetupState {
  const SetupSaving();
}

/// Saved; the page continues to Home.
final class SetupSaved extends SetupState {
  const SetupSaved();
}

final class SetupFailure extends SetupState {
  const SetupFailure(this.failure);

  final Failure failure;

  /// The server's message for the date of birth, if it refused it.
  String? get dateOfBirthError => failure.fieldError('date_of_birth');

  @override
  List<Object?> get props => [failure];
}
