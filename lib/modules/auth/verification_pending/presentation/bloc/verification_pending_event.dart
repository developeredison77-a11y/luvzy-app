import 'package:equatable/equatable.dart';

sealed class VerificationPendingEvent extends Equatable {
  const VerificationPendingEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: check every [VerificationPendingBloc.pollInterval].
final class VerificationPendingStarted extends VerificationPendingEvent {
  const VerificationPendingStarted();
}

/// "Check now", or the periodic check.
final class VerificationPendingCheckRequested extends VerificationPendingEvent {
  const VerificationPendingCheckRequested({this.manual = true});

  /// Pressed by the member (a failure is reported) or by the timer (quiet).
  final bool manual;

  @override
  List<Object?> get props => [manual];
}

final class VerificationPendingSignOutRequested
    extends VerificationPendingEvent {
  const VerificationPendingSignOutRequested();
}
