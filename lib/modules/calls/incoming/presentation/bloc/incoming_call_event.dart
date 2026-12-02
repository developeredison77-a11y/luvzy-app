import 'package:equatable/equatable.dart';

sealed class IncomingCallEvent extends Equatable {
  const IncomingCallEvent();

  @override
  List<Object?> get props => [];
}

/// The app started: listen for server-side call changes.
final class IncomingCallStarted extends IncomingCallEvent {
  const IncomingCallStarted();
}

/// A session started or its gate changed. Calls go boy to girl, so only
/// active girl accounts [canReceive].
final class IncomingCallSessionStarted extends IncomingCallEvent {
  const IncomingCallSessionStarted({required this.canReceive});

  final bool canReceive;

  @override
  List<Object?> get props => [canReceive];
}

final class IncomingCallSessionEnded extends IncomingCallEvent {
  const IncomingCallSessionEnded();
}

/// The app came to the foreground ([foreground]) or left it. Polling pauses
/// in the background.
final class IncomingCallForegroundChanged extends IncomingCallEvent {
  const IncomingCallForegroundChanged(this.foreground);

  final bool foreground;

  @override
  List<Object?> get props => [foreground];
}

/// A call of this member started ([inCall]) or ended. No polling during a
/// call.
final class IncomingCallActiveCallChanged extends IncomingCallEvent {
  const IncomingCallActiveCallChanged(this.inCall);

  final bool inCall;

  @override
  List<Object?> get props => [inCall];
}

/// The member answers ringing call [callId]; it must not ring again.
final class IncomingCallAnswered extends IncomingCallEvent {
  const IncomingCallAnswered(this.callId);

  final int callId;

  @override
  List<Object?> get props => [callId];
}

/// Accepting [callId] failed before it connected (for example permission
/// denied): it may ring again on the next poll.
final class IncomingCallReleased extends IncomingCallEvent {
  const IncomingCallReleased(this.callId);

  final int callId;

  @override
  List<Object?> get props => [callId];
}

/// The member declines the ringing call.
final class IncomingCallDeclined extends IncomingCallEvent {
  const IncomingCallDeclined();
}

// ---- Raised by the bloc itself ----

final class IncomingCallPollDue extends IncomingCallEvent {
  const IncomingCallPollDue();
}

/// The server says calls changed (realtime `calls`): poll at once.
final class IncomingCallServerChanged extends IncomingCallEvent {
  const IncomingCallServerChanged();
}
