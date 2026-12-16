import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

class NotificationsRemoteDataSource {
  const NotificationsRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /notifications?category=&page=`; the `all` tab sends no category,
  /// as on the website.
  Future<Map<String, Object?>> page({String? category, required int page}) =>
      _api.get(
        ApiSupport.notifications,
        query: {if (category != null) 'category': category, 'page': page},
      );

  /// `PATCH /notifications/{id}/read`.
  Future<Map<String, Object?>> markRead(int id) =>
      _api.patch(ApiSupport.notificationRead(id));

  /// `PATCH /notifications/read-all`.
  Future<Map<String, Object?>> markAllRead() =>
      _api.patch(ApiSupport.notificationsReadAll);

  /// `POST /notifications/{id}/engagement {event, source}`.
  Future<Map<String, Object?>> reportEngagement(
    int id, {
    required String event,
    required String source,
  }) => _api.post(
    ApiSupport.notificationEngagement(id),
    body: {'event': event, 'source': source},
  );

  /// `GET /notification-preferences`.
  Future<Map<String, Object?>> preferences() =>
      _api.get(ApiSupport.notificationPreferences);

  /// `PATCH /notification-preferences {promotional_notifications_enabled}`;
  /// never carries `notifications_enabled`.
  Future<Map<String, Object?>> setPromotionalEnabled(bool enabled) =>
      _api.patch(
        ApiSupport.notificationPreferences,
        body: {'promotional_notifications_enabled': enabled},
      );

  /// `PATCH /notification-preferences {offline_alerts_enabled}` (hosts only).
  Future<Map<String, Object?>> setOfflineAlertsEnabled(bool enabled) =>
      _api.patch(
        ApiSupport.notificationPreferences,
        body: {'offline_alerts_enabled': enabled},
      );

  /// `PATCH /notification-preferences {notifications_enabled}`.
  Future<Map<String, Object?>> setEnabled(bool enabled) => _api.patch(
    ApiSupport.notificationPreferences,
    body: {'notifications_enabled': enabled},
  );
}
