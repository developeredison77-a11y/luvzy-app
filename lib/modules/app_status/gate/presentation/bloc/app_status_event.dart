import 'package:equatable/equatable.dart';

sealed class AppStatusEvent extends Equatable {
  const AppStatusEvent();

  @override
  List<Object?> get props => [];
}

/// The app started: read the installed version, listen and fetch.
final class AppStatusStarted extends AppStatusEvent {
  const AppStatusStarted();
}

/// The app came to the foreground (fetches when the last read is old).
final class AppStatusResumed extends AppStatusEvent {
  const AppStatusResumed();
}

/// The app went to the background (the poll stops).
final class AppStatusBackgrounded extends AppStatusEvent {
  const AppStatusBackgrounded();
}

/// Realtime says the status changed.
final class AppStatusRealtimeChanged extends AppStatusEvent {
  const AppStatusRealtimeChanged();
}

/// An API answer (426, 503 maintenance) hints the status changed.
final class AppStatusHintReceived extends AppStatusEvent {
  const AppStatusHintReceived();
}

/// A call started or ended: a deferred block applies once it ended.
final class AppStatusCallActivityChanged extends AppStatusEvent {
  const AppStatusCallActivityChanged();
}

/// The member chose Later on the optional update.
final class AppStatusLaterTapped extends AppStatusEvent {
  const AppStatusLaterTapped();
}

/// The block screen's poll fired.
final class AppStatusPollTick extends AppStatusEvent {
  const AppStatusPollTick();
}

/// The member asked to open the store page of the current update or
/// migration.
final class AppStatusStoreOpenRequested extends AppStatusEvent {
  const AppStatusStoreOpenRequested();
}

/// The member asked to sign out from a block screen.
final class AppStatusLogoutRequested extends AppStatusEvent {
  const AppStatusLogoutRequested();
}
