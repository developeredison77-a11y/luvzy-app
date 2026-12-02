import '../repositories/auth_repository.dart';

/// Signs out: tells the server, then always forgets the token. The auth gate
/// returns the app to the welcome page.
class SignOut {
  const SignOut(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.signOut();
}
