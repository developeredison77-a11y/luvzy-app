import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';

sealed class RegisterState extends Equatable {
  const RegisterState();

  /// Laravel validation errors per field (`name`, `city`, `account_type`,
  /// `adult_consent`, …), as received.
  Map<String, List<String>> get fieldErrors => const {};

  @override
  List<Object?> get props => [];
}

final class RegisterInitial extends RegisterState {
  const RegisterInitial();
}

final class RegisterSubmitting extends RegisterState {
  const RegisterSubmitting();
}

/// The account exists and the member is signed in; the auth gate moves the
/// app on.
final class RegisterSuccess extends RegisterState {
  const RegisterSuccess();
}

/// Creating the account failed. [fieldErrors] shrinks as fields are edited.
final class RegisterFailure extends RegisterState {
  const RegisterFailure(this.failure, {required this.fieldErrors});

  final Failure failure;

  @override
  final Map<String, List<String>> fieldErrors;

  @override
  List<Object?> get props => [failure, fieldErrors];
}
