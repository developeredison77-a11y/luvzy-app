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

  /// `PATCH /notification-preferences {notifications_enabled}`.
  Future<Map<String, Object?>> setEnabled(bool enabled) => _api.patch(
    ApiSupport.notificationPreferences,
    body: {'notifications_enabled': enabled},
  );
}
