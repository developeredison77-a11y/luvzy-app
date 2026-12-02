import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

class SpotlightRemoteDataSource {
  const SpotlightRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /spotlight`.
  Future<Map<String, Object?>> settings() => _api.get(ApiSupport.spotlight);

  /// `GET /spotlight/availability?from&to`.
  Future<Map<String, Object?>> availability({
    required String from,
    required String to,
  }) => _api.get(
    ApiSupport.spotlightAvailability,
    query: {'from': from, 'to': to},
  );

  /// `POST /spotlight/quote {dates}` (30 a minute).
  Future<Map<String, Object?>> quote(List<String> dates) =>
      _api.post(ApiSupport.spotlightQuote, body: {'dates': dates});

  /// `POST /spotlight/bookings {dates, idempotency_key}` (6 a minute).
  Future<Map<String, Object?>> book({
    required List<String> dates,
    required String idempotencyKey,
  }) => _api.post(
    ApiSupport.spotlightBookings,
    body: {'dates': dates, 'idempotency_key': idempotencyKey},
  );

  /// `GET /spotlight/bookings`.
  Future<Map<String, Object?>> bookings() =>
      _api.get(ApiSupport.spotlightBookings);

  /// `GET /spotlight/current`.
  Future<Map<String, Object?>> current() =>
      _api.get(ApiSupport.spotlightCurrent);
}
