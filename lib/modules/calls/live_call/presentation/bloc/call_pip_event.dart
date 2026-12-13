sealed class CallPipEvent {
  const CallPipEvent();
}

/// Reads the device status and starts listening to the window.
final class CallPipStarted extends CallPipEvent {
  const CallPipStarted();
}

/// The window entered or left Picture-in-Picture.
final class CallPipChanged extends CallPipEvent {
  const CallPipChanged({required this.inPip, required this.dismissed});

  final bool inPip;

  /// The member closed the floating window instead of expanding it.
  final bool dismissed;
}

/// Whether leaving the app may turn the call into Picture-in-Picture now.
final class CallPipEligibilityChanged extends CallPipEvent {
  const CallPipEligibilityChanged(this.allowed);

  final bool allowed;
}

/// The member tapped the minimize button.
final class CallPipMinimizeRequested extends CallPipEvent {
  const CallPipMinimizeRequested();
}
