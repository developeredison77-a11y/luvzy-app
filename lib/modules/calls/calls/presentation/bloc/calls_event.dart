import 'package:equatable/equatable.dart';

import '../../../domain/entities/call_record.dart';

sealed class CallsEvent extends Equatable {
  const CallsEvent();

  @override
  List<Object?> get props => [];
}

/// The Calls page opened: check calling is on, load the hosts online (for
/// callers) and the call log, and follow call changes.
final class CallsStarted extends CallsEvent {
  const CallsStarted();
}

/// Pull to refresh: everything again.
final class CallsRefreshRequested extends CallsEvent {
  const CallsRefreshRequested();
}

final class CallableProfilesRetried extends CallsEvent {
  const CallableProfilesRetried();
}

final class CallHistoryRetried extends CallsEvent {
  const CallHistoryRetried();
}

/// The member swiped [call] away: hide it from the log.
final class CallHideRequested extends CallsEvent {
  const CallHideRequested(this.call);

  final CallRecord call;

  @override
  List<Object?> get props => [call];
}

/// Calls changed on the server or a call finished here: reload the log.
final class CallHistoryChanged extends CallsEvent {
  const CallHistoryChanged();
}
