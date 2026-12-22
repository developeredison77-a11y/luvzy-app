import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class ReferralsEvent extends Equatable {
  const ReferralsEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the summary and follow realtime `referrals` and
/// `wallet`.
final class ReferralsStarted extends ReferralsEvent {
  const ReferralsStarted();
}

final class ReferralsRetried extends ReferralsEvent {
  const ReferralsRetried();
}

/// Pull to refresh: starts over from page 1.
final class ReferralsRefreshRequested extends ReferralsEvent {
  const ReferralsRefreshRequested({this.done});

  final Completer<void>? done;
}

/// A realtime change: reloads from page 1 in the background, keeping the
/// rows already on screen until the fresh ones arrive.
final class ReferralsChanged extends ReferralsEvent {
  const ReferralsChanged();
}

final class ReferralsMoreRequested extends ReferralsEvent {
  const ReferralsMoreRequested();
}

final class ReferralsMoreRetried extends ReferralsEvent {
  const ReferralsMoreRetried();
}
