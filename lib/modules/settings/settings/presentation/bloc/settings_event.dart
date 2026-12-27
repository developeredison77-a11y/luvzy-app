import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../../auth/domain/entities/communication_settings.dart';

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

/// A host switched her "Offline alerts" push on or off.
final class SettingsOfflineAlertsToggled extends SettingsEvent {
  const SettingsOfflineAlertsToggled(this.enabled);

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

/// A girl switched one way of being reached on or off.
final class SettingsCommunicationToggled extends SettingsEvent {
  const SettingsCommunicationToggled(this.kind, this.enabled);

  final CommunicationKind kind;
  final bool enabled;

  @override
  List<Object?> get props => [kind, enabled];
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

/// The member switched promotional notifications (offers and campaigns) on
/// or off; essential notifications are not affected.
final class SettingsPromotionalToggled extends SettingsEvent {
  const SettingsPromotionalToggled(this.enabled);

  final bool enabled;

  @override
  List<Object?> get props => [enabled];
}

/// A call started or ended: a host's presence switch locks while it runs.
/// Internal: the bloc raises it from its own subscription.
final class SettingsCallInProgressChanged extends SettingsEvent {
  const SettingsCallInProgressChanged(this.inProgress);

  final bool inProgress;

  @override
  List<Object?> get props => [inProgress];
}
