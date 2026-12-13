import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// `GET /host/ratings` on the mobile API (hosts only; others get 403).
class RatingsRemoteDataSource {
  const RatingsRemoteDataSource(this._api);

  final DioApiClient _api;

  Future<Map<String, Object?>> ratings({
    required int page,
    required int perPage,
  }) => _api.get(
    ApiSupport.hostRatings,
    query: {'page': page, 'per_page': perPage},
  );
}
