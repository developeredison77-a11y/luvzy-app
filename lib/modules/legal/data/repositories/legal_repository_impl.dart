import '../../../../core/api/api_exception.dart';
import '../../domain/entities/legal_document.dart';
import '../../domain/repositories/legal_repository.dart';
import '../datasources/legal_remote_data_source.dart';
import '../models/legal_document_model.dart';

class LegalRepositoryImpl implements LegalRepository {
  const LegalRepositoryImpl(this._remote);

  final LegalRemoteDataSource _remote;

  @override
  Future<LegalDocument> document(LegalDocumentKind kind) => guardApi(() async {
    final document = LegalDocumentModel.fromResponse(
      await _remote.document(LegalDocumentModel.slugOf(kind)),
    );
    if (document == null) throw const ApiException(ApiErrorKind.badResponse);
    return document;
  });

  @override
  Future<void> acceptHostTerms(String version) =>
      guardApi(() => _remote.acceptHostTerms(version));

  @override
  Future<void> acceptMemberTerms({
    required String termsVersion,
    required String guidelinesVersion,
  }) => guardApi(
    () => _remote.acceptMemberTerms(termsVersion, guidelinesVersion),
  );
}
