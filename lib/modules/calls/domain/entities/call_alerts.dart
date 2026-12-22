/// Whether this device can ring for an incoming call while the app is closed.
class CallAlertsReadiness {
  const CallAlertsReadiness({
    required this.notifications,
    required this.fullScreen,
    this.callChannel = true,
    this.batteryOptimized,
    this.backgroundRestricted,
    this.powerSaveMode,
    this.manufacturer = '',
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

  /// The "incoming calls" notification category is not switched off.
  final bool callChannel;

  /// The system may limit LUVZY in the background; null when unknown.
  final bool? batteryOptimized;

  /// The user or the system restricted LUVZY's background use; null when
  /// unknown.
  final bool? backgroundRestricted;

  /// Battery Saver is on; null when unknown.
  final bool? powerSaveMode;

  /// Lower-case phone maker (`samsung`), empty when unknown.
  final String manufacturer;

  /// Only notifications and the lock-screen takeover decide this. The battery
  /// fields are advice: they never block and an unknown value is never a
  /// problem.
  bool get isReady => notifications && fullScreen;

  /// The phone may hold calls back in the background (advice only).
  bool get needsBatteryAdvice =>
      batteryOptimized == true || backgroundRestricted == true;

  bool get isPowerSaveOn => powerSaveMode == true;

  bool get isSamsung => manufacturer == 'samsung';
}

/// The answer to the system notification permission prompt.
enum CallAlertsPermissionResult { granted, denied, permanentlyDenied }

/// A page of the system settings that holds a call alert switch.
enum CallAlertsSetting { notifications, fullScreen, battery }
