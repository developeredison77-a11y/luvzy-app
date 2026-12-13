import '../../../calls/domain/entities/call_alerts.dart';
import '../../../calls/domain/usecases/open_call_alerts_settings.dart';
import '../entities/app_permission.dart';
import '../repositories/app_permissions_repository.dart';

/// Opens the phone settings page that holds [AppPermission]. The full-screen
/// call access lives in the calls module's own settings helper.
class OpenAppPermissionSettings {
  const OpenAppPermissionSettings(this._repository, this._openCallSettings);

  final AppPermissionsRepository _repository;
  final OpenCallAlertsSettings _openCallSettings;

  Future<void> call(AppPermission permission) {
    if (permission == AppPermission.fullScreenCalls) {
      return _openCallSettings(CallAlertsSetting.fullScreen);
    }
    return _repository.openSettings(permission);
  }
}
