/// Whether this device can ring for an incoming call while the app is closed.
class CallAlertsReadiness {
  const CallAlertsReadiness({
    required this.notifications,
    required this.fullScreen,
  });

  /// Where the platform has no such limits (iOS) or cannot tell.
  static const ready = CallAlertsReadiness(
    notifications: true,
    fullScreen: true,
  );

  /// App notifications are allowed and the ring channel is not blocked.
  final bool notifications;

  /// The call may take over a locked screen (Android 14+).
  final bool fullScreen;

  bool get isReady => notifications && fullScreen;
}

/// The answer to the system notification permission prompt.
enum CallAlertsPermissionResult { granted, denied, permanentlyDenied }

/// A page of the system settings that holds a call alert switch.
enum CallAlertsSetting { notifications, fullScreen }
