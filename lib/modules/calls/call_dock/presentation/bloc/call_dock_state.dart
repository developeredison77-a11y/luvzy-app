import 'package:equatable/equatable.dart';

/// Whether the full-screen call page is mounted. The floating call window
/// shows only while it is not.
sealed class CallDockState extends Equatable {
  const CallDockState();

  @override
  List<Object?> get props => [];
}

/// The call page is on screen: no floating window.
final class CallDockScreenShown extends CallDockState {
  const CallDockScreenShown();
}

/// No call page is mounted: an active call shows as a floating window.
final class CallDockScreenHidden extends CallDockState {
  const CallDockScreenHidden();
}
