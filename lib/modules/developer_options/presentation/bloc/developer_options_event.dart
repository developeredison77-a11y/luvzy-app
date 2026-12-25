import 'package:equatable/equatable.dart';

sealed class DeveloperOptionsEvent extends Equatable {
  const DeveloperOptionsEvent();

  @override
  List<Object?> get props => [];
}

/// The app started: check, and watch the lifecycle and calls.
final class DeveloperOptionsStarted extends DeveloperOptionsEvent {
  const DeveloperOptionsStarted();
}

/// The app came back to the foreground: check again.
final class DeveloperOptionsResumed extends DeveloperOptionsEvent {
  const DeveloperOptionsResumed();
}

/// The platform reported the switch flipping to [enabled] while the app was
/// alive (for example in Picture-in-Picture).
final class DeveloperOptionsSwitchChanged extends DeveloperOptionsEvent {
  const DeveloperOptionsSwitchChanged(this.enabled);

  final bool enabled;

  @override
  List<Object?> get props => [enabled];
}

/// A call started or ended ([inProgress] is the new value).
final class DeveloperOptionsCallActivityChanged extends DeveloperOptionsEvent {
  const DeveloperOptionsCallActivityChanged(this.inProgress);

  final bool inProgress;

  @override
  List<Object?> get props => [inProgress];
}

/// The member tapped Open Settings.
final class DeveloperOptionsOpenSettingsTapped extends DeveloperOptionsEvent {
  const DeveloperOptionsOpenSettingsTapped();
}

/// The member tapped Close App.
final class DeveloperOptionsCloseAppTapped extends DeveloperOptionsEvent {
  const DeveloperOptionsCloseAppTapped();
}
