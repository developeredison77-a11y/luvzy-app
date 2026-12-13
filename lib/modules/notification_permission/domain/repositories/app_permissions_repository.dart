import '../entities/app_permission.dart';

/// The phone permissions behind the permissions page, and the memory of
/// which sign-in it was already offered for. Never throws: a failing
/// platform reads as [AppPermissionStatus.notApplicable] (never nag over a
/// check that did not work).
abstract interface class AppPermissionsRepository {
  /// Every permission this device can report, except the full-screen call
  /// access (owned by the calls module).
  Future<Map<AppPermission, AppPermissionStatus>> statuses();

  /// Shows the system prompt for a runtime permission (when the system still
  /// allows it) and returns the resulting status.
  Future<AppPermissionStatus> request(AppPermission permission);

  /// Opens the phone settings page that holds [permission].
  Future<void> openSettings(AppPermission permission);

  /// True the first time it is called for [sessionId], false afterwards (and
  /// when the memory cannot be read or written).
  Future<bool> claimPromptSession(String sessionId);
}
