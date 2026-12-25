import 'package:equatable/equatable.dart';

sealed class DeveloperOptionsState extends Equatable {
  const DeveloperOptionsState();

  /// True while the app must not be used.
  bool get blocked => false;

  @override
  List<Object?> get props => [];
}

/// Not checked yet (the app is shown; the first check is a local read).
final class DeveloperOptionsChecking extends DeveloperOptionsState {
  const DeveloperOptionsChecking();
}

/// Developer Options are off, or this build does not enforce the rule.
final class DeveloperOptionsAllowed extends DeveloperOptionsState {
  const DeveloperOptionsAllowed();
}

/// Developer Options are on: the app is blocked.
final class DeveloperOptionsBlocked extends DeveloperOptionsState {
  const DeveloperOptionsBlocked();

  @override
  bool get blocked => true;
}
