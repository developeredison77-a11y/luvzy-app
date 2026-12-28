import '../repositories/auth_repository.dart';

/// Saves the member's own date of birth, once (the 18+ confirmation).
class ConfirmDateOfBirth {
  const ConfirmDateOfBirth(this._repository);

  final AuthRepository _repository;

  Future<void> call(DateTime dateOfBirth) =>
      _repository.confirmDateOfBirth(dateOfBirth);
}
