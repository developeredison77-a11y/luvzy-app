import '../entities/call_outcomes.dart';
import '../services/call_device_services.dart';

class RequestCallPermissions {
  const RequestCallPermissions(this._permissions);

  final CallPermissions _permissions;

  Future<CallPermissionResult> call({required bool video}) =>
      _permissions.request(video: video);
}
