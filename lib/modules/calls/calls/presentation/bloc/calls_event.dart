import 'package:equatable/equatable.dart';

import '../../../domain/entities/call_record.dart';

sealed class CallsEvent extends Equatable {
  const CallsEvent();

  @override
  List<Object?> get props => [];
}

/// The Calls page opened: check calling is on, load the first page of the
/// call log, and follow call changes.
final class CallsStarted extends CallsEvent {
  const CallsStarted();
}

/// Pull to refresh: everything again.
final class CallsRefreshRequested extends CallsEvent {
  const CallsRefreshRequested();
}

final class CallHistoryRetried extends CallsEvent {
  const CallHistoryRetried();
}

/// The list is near its end: load the next page of the log.
final class CallHistoryMoreRequested extends CallsEvent {
  const CallHistoryMoreRequested();
}

/// Try again after loading the next page failed.
final class CallHistoryMoreRetried extends CallsEvent {
  const CallHistoryMoreRetried();
}

/// The member swiped [call] away: hide it from the log.
final class CallHideRequested extends CallsEvent {
  const CallHideRequested(this.call);

  final CallRecord call;

  @override
  List<Object?> get props => [call];
}

/// The member confirmed "Clear history": remove their finished calls from
/// the log.
final class CallHistoryClearRequested extends CallsEvent {
  const CallHistoryClearRequested();
}

/// Calls changed on the server or a call finished here: merge the newest
/// page into the loaded log.
final class CallHistoryChanged extends CallsEvent {
  const CallHistoryChanged();
}
