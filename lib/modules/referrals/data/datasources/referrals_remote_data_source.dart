import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// `GET /referrals` on the mobile API (boys only; others get 403).
class ReferralsRemoteDataSource {
  const ReferralsRemoteDataSource(this._api);

  final DioApiClient _api;

  Future<Map<String, Object?>> summary({required int page}) =>
      _api.get(ApiSupport.referrals, query: {'page': page});
}
