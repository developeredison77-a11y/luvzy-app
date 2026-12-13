import '../repositories/auth_repository.dart';

/// An opaque id of the current sign-in: it changes with every login or
/// registration and stays the same across app restarts. Null when unknown.
class GetSessionId {
  const GetSessionId(this._repository);

  final AuthRepository _repository;

  Future<String?> call() => _repository.sessionId();
}
