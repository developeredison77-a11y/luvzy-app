import 'package:equatable/equatable.dart';

sealed class CallDockEvent extends Equatable {
  const CallDockEvent();

  @override
  List<Object?> get props => [];
}

/// The full-screen call page mounted. Counted: a second page on top of a
/// first one keeps the dock hidden until both are gone.
final class CallDockScreenAttached extends CallDockEvent {
  const CallDockScreenAttached();
}

/// A full-screen call page was disposed.
final class CallDockScreenDetached extends CallDockEvent {
  const CallDockScreenDetached();
}

/// The member wants to leave the call page for the rest of the app. With the
/// lock screen up the phone must be unlocked first; [onAnswer] gets true
/// when the page may close, false when it must stay.
final class CallDockMinimizeRequested extends CallDockEvent {
  const CallDockMinimizeRequested(this.onAnswer);

  final void Function(bool allowed) onAnswer;

  @override
  List<Object?> get props => [onAnswer];
}

/// The call page is about to close itself (it is popping): until it detaches
/// the dock says it is leaving, so a call that starts meanwhile can still get
/// a full screen.
final class CallDockScreenLeaving extends CallDockEvent {
  const CallDockScreenLeaving();
}

/// Another page was pushed over the full-screen call page ([covered] true) or
/// popped off it again. A covered call page does not count as on screen: the
/// native side must not keep the app over the lock screen for a page that
/// could reach the rest of the app (dialogs and sheets do not count).
final class CallDockScreenCovered extends CallDockEvent {
  const CallDockScreenCovered(this.covered);

  final bool covered;

  @override
  List<Object?> get props => [covered];
}
