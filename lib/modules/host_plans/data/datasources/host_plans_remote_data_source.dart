import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

class HostPlansRemoteDataSource {
  const HostPlansRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /host/plans`.
  Future<Map<String, Object?>> plans() => _api.get(ApiSupport.hostPlans);

  /// `GET /host/plans/current`.
  Future<Map<String, Object?>> current() =>
      _api.get(ApiSupport.hostPlanCurrent);

  /// `PUT /host/plans/selection {plan_id}` (6 a minute).
  Future<Map<String, Object?>> select(int planId) =>
      _api.put(ApiSupport.hostPlanSelection, body: {'plan_id': planId});
}
