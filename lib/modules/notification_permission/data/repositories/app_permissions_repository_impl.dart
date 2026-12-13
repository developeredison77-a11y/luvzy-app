import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/app_permission.dart';
import '../../domain/repositories/app_permissions_repository.dart';
import '../datasources/app_permission_source.dart';
import '../datasources/notification_prompt_store.dart';

/// Android 13 (API 33): where the notification permission has a system
/// prompt. Below it, "off" means switched off in the phone settings.
const _androidNotificationPromptSdk = 33;

/// Android 12 (API 31): where "Nearby devices" (Bluetooth connect) exists.
const _androidNearbyDevicesSdk = 31;

class AppPermissionsRepositoryImpl implements AppPermissionsRepository {
  const AppPermissionsRepositoryImpl(this._source, this._store);

  final AppPermissionSource _source;
  final NotificationPromptStore _store;

  @override
  Future<Map<AppPermission, AppPermissionStatus>> statuses() async {
    final access = await _deviceAccess();
    final sdk = access.androidSdk;
    final nearbyExists = sdk != null && sdk >= _androidNearbyDevicesSdk;
    return {
      AppPermission.notifications: _noPromptBelowAndroid13(
        await _runtime(AppPermission.notifications),
        sdk,
      ),
      AppPermission.camera: await _runtime(AppPermission.camera),
      AppPermission.microphone: await _runtime(AppPermission.microphone),
      AppPermission.nearbyDevices: nearbyExists
          ? await _runtime(AppPermission.nearbyDevices)
          : AppPermissionStatus.notApplicable,
      AppPermission.pictureInPicture: !access.pictureInPictureAvailable
          ? AppPermissionStatus.notApplicable
          : access.pictureInPictureEnabled
          ? AppPermissionStatus.granted
          : AppPermissionStatus.denied,
    };
  }

  /// Android below 13 has no notification prompt (the plugin answers denied
  /// with no dialog), so off there can only be fixed in the settings.
  static AppPermissionStatus _noPromptBelowAndroid13(
    AppPermissionStatus status,
    int? sdk,
  ) =>
      status == AppPermissionStatus.denied &&
          sdk != null &&
          sdk < _androidNotificationPromptSdk
      ? AppPermissionStatus.permanentlyDenied
      : status;

  Future<DeviceAccess> _deviceAccess() async {
    try {
      return await _source.deviceAccess();
    } catch (_) {
      return DeviceAccess.none;
    }
  }

  Future<AppPermissionStatus> _runtime(AppPermission permission) async {
    try {
      return _map(await _source.status(permission));
    } catch (_) {
      return AppPermissionStatus.notApplicable;
    }
  }

  @override
  Future<AppPermissionStatus> request(AppPermission permission) async {
    try {
      if (permission == AppPermission.notifications) {
        await _store.markRequested();
      }
      return _map(await _source.request(permission));
    } catch (_) {
      return AppPermissionStatus.denied;
    }
  }

  @override
  Future<void> openSettings(AppPermission permission) async {
    try {
      if (permission == AppPermission.pictureInPicture) {
        await _source.openPictureInPictureSettings();
      } else {
        await _source.openAppSettingsPage();
      }
    } catch (_) {}
  }

  @override
  Future<bool> claimPromptSession(String sessionId) =>
      _store.claimSession(sessionId);

  static AppPermissionStatus _map(PermissionStatus status) {
    if (status.isGranted || status.isLimited || status.isProvisional) {
      return AppPermissionStatus.granted;
    }
    // Restricted (parental controls): the member cannot change it here.
    if (status.isRestricted) return AppPermissionStatus.notApplicable;
    return status.isPermanentlyDenied
        ? AppPermissionStatus.permanentlyDenied
        : AppPermissionStatus.denied;
  }
}
