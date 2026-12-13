import 'package:equatable/equatable.dart';

import '../../../domain/entities/call_record.dart';

sealed class IncomingCallState extends Equatable {
  const IncomingCallState();

  @override
  List<Object?> get props => [];
}

/// Nothing is ringing.
final class IncomingCallIdle extends IncomingCallState {
  const IncomingCallIdle();
}

/// [call] rings for this member.
final class IncomingCallRinging extends IncomingCallState {
  const IncomingCallRinging(this.call);

  final CallRecord call;

  @override
  List<Object?> get props => [call];
}

/// The member answered [call] from the system notification and it still
/// rings: the host accepts it without showing the ring screen.
final class IncomingCallAnswering extends IncomingCallState {
  const IncomingCallAnswering(this.call);

  final CallRecord call;

  @override
  List<Object?> get props => [call];
}

/// The member answered from the notification but the call is over (the
/// caller hung up, it rang out or it could not be read).
final class IncomingCallAnswerUnavailable extends IncomingCallState {
  const IncomingCallAnswerUnavailable();
}
