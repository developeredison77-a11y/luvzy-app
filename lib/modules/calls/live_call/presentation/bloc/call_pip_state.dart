import 'package:equatable/equatable.dart';

sealed class CallPipState extends Equatable {
  const CallPipState();
}

/// The app window is full screen.
final class CallPipFullScreen extends CallPipState {
  const CallPipFullScreen({this.canMinimize = false});

  /// The call can be minimized (Android: Picture-in-Picture or background).
  final bool canMinimize;

  @override
  List<Object?> get props => [canMinimize];
}

/// The app window is a Picture-in-Picture window.
final class CallPipShowing extends CallPipState {
  const CallPipShowing();

  @override
  List<Object?> get props => const [];
}
