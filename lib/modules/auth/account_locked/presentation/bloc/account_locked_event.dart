import 'package:equatable/equatable.dart';

sealed class AccountLockedEvent extends Equatable {
  const AccountLockedEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: check every [AccountLockedBloc.pollInterval].
final class AccountLockedStarted extends AccountLockedEvent {
  const AccountLockedStarted();
}

/// "Check now", or the periodic check.
final class AccountLockedCheckRequested extends AccountLockedEvent {
  const AccountLockedCheckRequested({this.manual = true});

  /// Pressed by the member (a failure is reported) or by the timer (quiet).
  final bool manual;

  @override
  List<Object?> get props => [manual];
}

final class AccountLockedSignOutRequested extends AccountLockedEvent {
  const AccountLockedSignOutRequested();
}
