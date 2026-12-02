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
