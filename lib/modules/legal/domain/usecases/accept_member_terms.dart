import '../repositories/legal_repository.dart';

/// Records the member's acceptance of the current Terms of Service and
/// Community Guidelines. Only an explicit member action calls it.
class AcceptMemberTerms {
  const AcceptMemberTerms(this._repository);

  final LegalRepository _repository;

  Future<void> call({
    required String termsVersion,
    required String guidelinesVersion,
  }) => _repository.acceptMemberTerms(
    termsVersion: termsVersion,
    guidelinesVersion: guidelinesVersion,
  );
}
