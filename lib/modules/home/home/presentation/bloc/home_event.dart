import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../../discovery/domain/entities/active_profile.dart';

sealed class HomeEvent extends Equatable {
  const HomeEvent();

  @override
  List<Object?> get props => [];
}

/// The Home page appeared: load the profile, the members online now and
/// (for boys) the coin balance, and follow realtime changes.
final class HomeStarted extends HomeEvent {
  const HomeStarted();
}

/// Reload everything quietly (pull to refresh, or Retry after a failed
/// first load). [done] completes when the reload ended.
final class HomeRefreshRequested extends HomeEvent {
  const HomeRefreshRequested({this.done});

  final Completer<void>? done;
}

/// Retry the members strip after it failed.
final class HomeActiveRetried extends HomeEvent {
  const HomeActiveRetried();
}

/// The members online now may have changed (realtime).
final class HomeActiveRefreshRequested extends HomeEvent {
  const HomeActiveRefreshRequested();
}

final class HomeProfileRefreshRequested extends HomeEvent {
  const HomeProfileRefreshRequested();
}

final class HomeWalletRefreshRequested extends HomeEvent {
  const HomeWalletRefreshRequested();
}

/// The server reported the caller's coin balance during a call.
final class HomeBalanceReported extends HomeEvent {
  const HomeBalanceReported(this.balance);

  final int balance;

  @override
  List<Object?> get props => [balance];
}

/// The server applied a presence (from any screen).
final class HomePresenceApplied extends HomeEvent {
  const HomePresenceApplied(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

/// A girl sends or withdraws interest in an online boy.
final class HomeInterestToggled extends HomeEvent {
  const HomeInterestToggled(this.profile);

  final ActiveProfile profile;

  @override
  List<Object?> get props => [profile];
}

/// The girl switched her presence on the Home card.
final class HomePresenceToggled extends HomeEvent {
  const HomePresenceToggled(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}
