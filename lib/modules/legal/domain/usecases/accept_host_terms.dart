import '../repositories/legal_repository.dart';

/// Records the host's acceptance of the current Host Terms version.
class AcceptHostTerms {
  const AcceptHostTerms(this._repository);

  final LegalRepository _repository;

  Future<void> call(String version) => _repository.acceptHostTerms(version);
}
