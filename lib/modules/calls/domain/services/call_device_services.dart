import '../entities/call_alerts.dart';
import '../entities/incoming_call_system_action.dart';
import '../entities/call_outcomes.dart';
import '../entities/ongoing_call_ui.dart';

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

/// The ringback tone the caller hears while the other side rings (Android:
/// a looping tone, no asset). [speaker] says whether the call audio is on the
/// loudspeaker (video default) or the earpiece (audio default); a headset
/// always wins natively.
///
/// Implementations never throw; all calls are safe to repeat.
abstract class CallRingback {
  Future<void> start({required bool speaker});

  /// The member moved the audio while it rings: play the tone again on the
  /// stream of the new route.
  Future<void> restart({required bool speaker});
  Future<void> stop();
}

/// The system side of an incoming call (Android: the call notification and
/// the lock-screen flags), reached through a platform channel.
///
/// Implementations never throw and do nothing where the platform has no
/// such side.
abstract class IncomingCallSystemUi {
  /// The action that launched the app (cold start), once; null when none.
  Future<IncomingCallSystemAction?> takeLaunchAction();

  /// Actions raised while the app runs.
  Stream<IncomingCallSystemAction> get actions;

  /// The in-app ring for [callId] ended: remove its system notification.
  Future<void> dismiss(int callId);

  /// The in-app incoming screen shows [callId]: the native side rings it
  /// audibly. Idempotent per call, so a push and a realtime event never ring
  /// it twice.
  Future<void> startRing(int callId);

  /// The in-app incoming screen no longer shows [callId] (answered, declined,
  /// cancelled, expired or left): stop the audible ring.
  Future<void> stopRing(int callId);

  /// A call of this member is running ([active]) or over.
  Future<void> setCallInProgress(bool active);

  /// Whether the device can ring while the app is closed.
  Future<CallAlertsReadiness> readiness();

  /// Opens the system page of [setting].
  Future<void> openSettings(CallAlertsSetting setting);
}

/// The runtime notification permission (Android 13+), asked on its own so the
/// app can explain it first.
abstract class CallAlertsPermission {
  /// Shows the system prompt when it can; never throws.
  Future<CallAlertsPermissionResult> request();
}

/// What the call alerts setup remembers on this install.
abstract class CallAlertsPreferences {
  /// True exactly once per install: the first call, which then marks it done.
  Future<bool> claimAutoPrompt();

  /// The member already read the explanation and went on to the prompt.
  Future<bool> explained();

  Future<void> markExplained();

  /// The member closed the battery advice in this app version.
  Future<bool> batteryAdviceDismissed();

  Future<void> dismissBatteryAdvice();
}

/// The system side of a running call: the ongoing-call notification and the
/// Picture-in-Picture actions (Android), reached through a platform channel.
///
/// Implementations never throw and do nothing where the platform has no
/// such side.
abstract class OngoingCallControls {
  /// Actions the member raised from the notification or the floating window.
  Stream<CallControlAction> get actions;

  /// Tells the system side what the call looks like now. Sent only when it
  /// changes, never per clock tick.
  Future<void> update(OngoingCallSnapshot snapshot);
}

/// Picture-in-Picture of the app window while a call runs (Android).
///
/// Implementations never throw and report "unavailable" elsewhere.
abstract class CallPictureInPicture {
  Future<CallPipStatus> status();

  /// Window enter/exit events.
  Stream<CallPipChange> get changes;

  /// Whether leaving the app may turn the window into Picture-in-Picture.
  Future<void> setAllowed(bool allowed);

  /// Minimizes the call: Picture-in-Picture, else the background.
  Future<CallMinimizeResult> minimize();
}

/// The device lock screen, as far as an in-app call minimize needs it. The
/// call may show over the lock screen only with its full screen up; leaving
/// that screen for the rest of the app needs the phone unlocked first.
///
/// Implementations never throw; where the platform has no lock screen they
/// answer "not locked".
abstract class CallKeyguard {
  /// Whether the device lock screen is up.
  Future<bool> isLocked();

  /// Asks the member to unlock. True when the phone is (now) unlocked; false
  /// when the member cancelled or the platform cannot ask.
  Future<bool> requestDismiss();

  /// The full-screen call page is on screen ([visible]) or gone (minimized to
  /// the in-app window). Only a visible call page may show over the lock
  /// screen.
  Future<void> setCallScreenVisible(bool visible);
}
