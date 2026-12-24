import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// `GET /app-status` (public). Throws `ApiException`.
class AppStatusRemoteDataSource {
  const AppStatusRemoteDataSource(this._api);

  final DioApiClient _api;

  Future<Map<String, Object?>> status() =>
      _api.get(ApiSupport.appStatus, auth: false);
}
