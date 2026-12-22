import 'package:equatable/equatable.dart';

sealed class CallAlertsEvent extends Equatable {
  const CallAlertsEvent();

  @override
  List<Object?> get props => [];
}

/// The Calls page opened.
final class CallAlertsStarted extends CallAlertsEvent {
  const CallAlertsStarted();
}

/// The app came back to the foreground (maybe from the system settings).
final class CallAlertsResumed extends CallAlertsEvent {
  const CallAlertsResumed();
}

/// The banner button was tapped.
final class CallAlertsEnableRequested extends CallAlertsEvent {
  const CallAlertsEnableRequested();
}

/// "Continue" on the explanation sheet.
final class CallAlertsExplanationAccepted extends CallAlertsEvent {
  const CallAlertsExplanationAccepted();
}

/// The explanation sheet was closed without continuing.
final class CallAlertsExplanationDismissed extends CallAlertsEvent {
  const CallAlertsExplanationDismissed();
}

/// The battery advice was closed.
final class CallAlertsAdviceDismissed extends CallAlertsEvent {
  const CallAlertsAdviceDismissed();
}
