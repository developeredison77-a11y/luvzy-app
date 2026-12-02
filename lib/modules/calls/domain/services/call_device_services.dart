import '../entities/call_outcomes.dart';

/// Runtime microphone/camera access, requested right before a call starts.
abstract class CallPermissions {
  Future<CallPermissionResult> request({required bool video});

  /// Opens the app's page in the system settings.
  Future<void> openSettings();
}

/// Keeps the microphone (and camera for video) alive while the app is in the
/// background during a call (Android foreground service).
///
/// Implementations never throw; a failure is logged and the call goes on.
abstract class CallBackgroundService {
  Future<void> start({required bool video});
  Future<void> stop();
}
