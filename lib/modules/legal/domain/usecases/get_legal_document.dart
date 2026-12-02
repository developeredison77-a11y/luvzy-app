import '../entities/legal_document.dart';
import '../repositories/legal_repository.dart';

class GetLegalDocument {
  const GetLegalDocument(this._repository);

  final LegalRepository _repository;

  Future<LegalDocument> call(LegalDocumentKind kind) =>
      _repository.document(kind);
}
