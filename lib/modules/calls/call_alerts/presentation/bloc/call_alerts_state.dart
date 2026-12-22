import 'package:equatable/equatable.dart';

sealed class CallAlertsState extends Equatable {
  const CallAlertsState();

  @override
  List<Object?> get props => [];
}

/// Nothing to show yet: not checked, a boy, or still checking.
final class CallAlertsInitial extends CallAlertsState {
  const CallAlertsInitial();
}

/// Alerts work: no banner.
final class CallAlertsReady extends CallAlertsState {
  const CallAlertsReady();
}

/// Notifications are off: the banner offers to turn them on.
final class CallAlertsNotificationsOff extends CallAlertsState {
  const CallAlertsNotificationsOff();
}

/// Same banner, and the page shows the explanation sheet.
final class CallAlertsExplaining extends CallAlertsState {
  const CallAlertsExplaining();
}

/// Notifications work but the lock screen takeover (Android 14+) is off.
final class CallAlertsFullScreenOff extends CallAlertsState {
  const CallAlertsFullScreenOff();
}

/// Everything required works; only the low-priority battery advice is left.
/// The banner shows it and the member can close it (once per app version).
final class CallAlertsBatteryAdvice extends CallAlertsState {
  const CallAlertsBatteryAdvice();
}
