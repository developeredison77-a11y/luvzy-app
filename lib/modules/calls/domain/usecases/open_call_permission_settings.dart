import '../services/call_device_services.dart';

class OpenCallPermissionSettings {
  const OpenCallPermissionSettings(this._permissions);

  final CallPermissions _permissions;

  Future<void> call() => _permissions.openSettings();
}
