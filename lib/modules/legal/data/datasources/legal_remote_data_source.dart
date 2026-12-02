import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// `/documents/{slug}` (public) and `/host-terms/acceptance`. Throws
/// `ApiException`.
class LegalRemoteDataSource {
  const LegalRemoteDataSource(this._api);

  final DioApiClient _api;

  Future<Map<String, Object?>> document(String slug) =>
      _api.get(ApiSupport.document(slug), auth: false);

  Future<void> acceptHostTerms(String version) => _api.post(
    ApiSupport.hostTermsAcceptance,
    body: {'version': version, 'accepted': true},
  );
}
