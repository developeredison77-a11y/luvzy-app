import '../entities/legal_document.dart';

/// Public legal documents and the host's Host Terms acceptance. Every method
/// throws a `Failure` when it fails.
abstract interface class LegalRepository {
  /// `GET /documents/{slug}` (no sign-in needed).
  Future<LegalDocument> document(LegalDocumentKind kind);

  /// `POST /host-terms/acceptance` for [version] (the current one).
  Future<void> acceptHostTerms(String version);

  /// `POST /legal/acceptance` for the current versions.
  Future<void> acceptMemberTerms({
    required String termsVersion,
    required String guidelinesVersion,
  });
}
