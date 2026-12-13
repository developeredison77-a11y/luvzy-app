import '../api/api_support.dart';
import '../api/dio_api_client.dart';
import 'push_messaging.dart';

/// `POST /devices` on the mobile API: tells the server where to push.
class PushDeviceRemoteDataSource {
  const PushDeviceRemoteDataSource(this._api);

  final DioApiClient _api;

  /// Idempotent on the server (upsert by id); a one-line change if the
  /// wire names move. [notificationsPermission] is `granted`, `denied` or
  /// `unknown`; the server stores it to tell "the member turned
  /// notifications off" from "the push failed". Null leaves it out.
  Future<void> register(
    PushRegistration registration, {
    String? notificationsPermission,
  }) => _api.post(
    ApiSupport.devices,
    body: {
      'fid': registration.id,
      'platform': 'android',
      'app_version': registration.appVersion,
      if (notificationsPermission != null)
        'notifications_permission': notificationsPermission,
    },
  );
}
