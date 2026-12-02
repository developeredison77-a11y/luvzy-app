import '../entities/account.dart';
import '../entities/registration.dart';
import '../repositories/auth_repository.dart';

/// Creates the account for a verified number and signs in.
class RegisterAccount {
  const RegisterAccount(this._repository);

  final AuthRepository _repository;

  Future<Account> call(Registration registration) =>
      _repository.register(registration);
}

/// Saves the first-profile details after registration.
class CompleteProfileSetup {
  const CompleteProfileSetup(this._repository);

  final AuthRepository _repository;

  Future<void> call(ProfileSetup setup) => _repository.completeSetup(setup);
}
