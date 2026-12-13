import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/notification_permission_status.dart';
import '../../domain/repositories/notification_permission_repository.dart';
import '../datasources/notification_permission_source.dart';
import '../datasources/notification_prompt_store.dart';

class NotificationPermissionRepositoryImpl
    implements NotificationPermissionRepository {
  const NotificationPermissionRepositoryImpl(this._source, this._store);

  final NotificationPermissionSource _source;
  final NotificationPromptStore _store;

  @override
  Future<NotificationPermissionStatus> status() async {
    try {
      return _map(await _source.status(), await _store.requested());
    } catch (_) {
      return NotificationPermissionStatus.denied;
    }
  }

  @override
  Future<NotificationPermissionStatus> request() async {
    try {
      await _store.markRequested();
      return _map(await _source.request(), true);
    } catch (_) {
      return NotificationPermissionStatus.denied;
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      await _source.openSettings();
    } catch (_) {}
  }

  static NotificationPermissionStatus _map(
    PermissionStatus status,
    bool requestedBefore,
  ) {
    if (status.isGranted || status.isLimited || status.isProvisional) {
      return NotificationPermissionStatus.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return NotificationPermissionStatus.permanentlyDenied;
    }
    return requestedBefore
        ? NotificationPermissionStatus.denied
        : NotificationPermissionStatus.notDetermined;
  }
}
