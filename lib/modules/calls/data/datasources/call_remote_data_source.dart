import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// `/calls` on the mobile API. Answers are
/// returned as decoded JSON; [DioApiClient] throws `ApiException`.
class CallRemoteDataSource {
  const CallRemoteDataSource(this._api);

  final DioApiClient _api;

  Future<Map<String, Object?>> config() => _api.get(ApiSupport.callConfig);

  Future<Map<String, Object?>> create(Map<String, Object?> body) =>
      _api.post(ApiSupport.calls, body: body);

  Future<Map<String, Object?>> randomMatch(Map<String, Object?> body) =>
      _api.post(ApiSupport.callRandomMatch, body: body);

  Future<Map<String, Object?>> incoming() => _api.get(ApiSupport.incomingCalls);

  Future<Map<String, Object?>> get(int id) => _api.get(ApiSupport.call(id));

  Future<Map<String, Object?>> accept(int id) =>
      _api.post(ApiSupport.callAccept(id));

  Future<Map<String, Object?>> reject(int id) =>
      _api.post(ApiSupport.callReject(id));

  Future<Map<String, Object?>> cancel(int id) =>
      _api.post(ApiSupport.callCancel(id));

  Future<Map<String, Object?>> heartbeat(int id) =>
      _api.post(ApiSupport.callHeartbeat(id));

  Future<Map<String, Object?>> end(int id, String reason) =>
      _api.post(ApiSupport.callEnd(id), body: {'reason': reason});

  Future<Map<String, Object?>> rate(int id, Map<String, Object?> body) =>
      _api.post(ApiSupport.callRating(id), body: body);

  Future<Map<String, Object?>> skipRating(int id) =>
      _api.post(ApiSupport.callRatingSkip(id));

  Future<Map<String, Object?>> sendGift(int id, Map<String, Object?> body) =>
      _api.post(ApiSupport.callGifts(id), body: body);

  Future<Map<String, Object?>> giftCatalog() =>
      _api.get(ApiSupport.callGiftCatalog);

  Future<Map<String, Object?>> requestGift(int id, int giftId) =>
      _api.post(ApiSupport.callGiftRequests(id), body: {'gift_id': giftId});

  Future<Map<String, Object?>> acceptGiftRequest(
    int id,
    int requestId,
    Map<String, Object?> body,
  ) => _api.post(ApiSupport.callGiftRequestAccept(id, requestId), body: body);

  Future<Map<String, Object?>> declineGiftRequest(int id, int requestId) =>
      _api.post(ApiSupport.callGiftRequestDecline(id, requestId));

  Future<Map<String, Object?>> cancelGiftRequest(int id, int requestId) =>
      _api.post(ApiSupport.callGiftRequestCancel(id, requestId));

  Future<Map<String, Object?>> token(int id) =>
      _api.post(ApiSupport.callToken(id));

  Future<Map<String, Object?>> history(int page) =>
      _api.get(ApiSupport.calls, query: {'page': page});

  Future<Map<String, Object?>> hide(int id) => _api.delete(ApiSupport.call(id));

  Future<Map<String, Object?>> clearHistory(int upToId) =>
      _api.post(ApiSupport.callHistoryClear, body: {'up_to_id': upToId});
}
