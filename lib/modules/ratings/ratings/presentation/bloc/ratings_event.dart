import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class RatingsEvent extends Equatable {
  const RatingsEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the ratings and follow realtime `earnings`.
final class RatingsStarted extends RatingsEvent {
  const RatingsStarted();
}

final class RatingsRetried extends RatingsEvent {
  const RatingsRetried();
}

/// Pull to refresh: starts over from page 1.
final class RatingsRefreshRequested extends RatingsEvent {
  const RatingsRefreshRequested({this.done});

  final Completer<void>? done;
}

/// A realtime change: merges the newest page and refreshes the totals,
/// keeping the rows already on screen.
final class RatingsChanged extends RatingsEvent {
  const RatingsChanged();
}

final class RatingsMoreRequested extends RatingsEvent {
  const RatingsMoreRequested();
}

final class RatingsMoreRetried extends RatingsEvent {
  const RatingsMoreRetried();
}
