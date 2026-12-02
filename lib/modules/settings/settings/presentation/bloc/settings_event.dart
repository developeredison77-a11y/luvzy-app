import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class SettingsEvent extends Equatable {
  const SettingsEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the account and start listening for changes.
final class SettingsStarted extends SettingsEvent {
  const SettingsStarted();
}

/// Reload after a failure (Retry), showing the loading state.
final class SettingsRetried extends SettingsEvent {
  const SettingsRetried();
}

/// Reload quietly (realtime change or pull-to-refresh); the page stays.
final class SettingsRefreshRequested extends SettingsEvent {
  const SettingsRefreshRequested({this.done});

  /// Completed when the reload ended (for the pull-to-refresh indicator).
  final Completer<void>? done;

  @override
  List<Object?> get props => [done];
}

final class SettingsNotificationsToggled extends SettingsEvent {
  const SettingsNotificationsToggled(this.enabled);

  final bool enabled;

  @override
  List<Object?> get props => [enabled];
}

final class SettingsPresenceToggled extends SettingsEvent {
  const SettingsPresenceToggled(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

/// The server applied a presence set elsewhere in the app.
final class SettingsPresenceApplied extends SettingsEvent {
  const SettingsPresenceApplied(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

final class SettingsSignOutRequested extends SettingsEvent {
  const SettingsSignOutRequested();
}
