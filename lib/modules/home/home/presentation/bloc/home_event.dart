import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../../discovery/domain/entities/active_profile.dart';

sealed class HomeEvent extends Equatable {
  const HomeEvent();

  @override
  List<Object?> get props => [];
}

/// The Home page appeared: load the profile and every section on its own,
/// and follow realtime changes.
final class HomeStarted extends HomeEvent {
  const HomeStarted();
}

/// Reload everything quietly (pull to refresh, or Retry after a failed
/// first load). [done] completes when the reload ended.
final class HomeRefreshRequested extends HomeEvent {
  const HomeRefreshRequested({this.done});

  final Completer<void>? done;
}

/// Retry the active members section after it failed (it shows its loading
/// placeholders again).
final class HomeActiveRetried extends HomeEvent {
  const HomeActiveRetried();
}

/// The members online now may have changed (realtime, or "Check again").
final class HomeActiveRefreshRequested extends HomeEvent {
  const HomeActiveRefreshRequested();
}

/// Retry the "Liked you" section after it failed.
final class HomeLikesRetried extends HomeEvent {
  const HomeLikesRetried();
}

final class HomeLikesRefreshRequested extends HomeEvent {
  const HomeLikesRefreshRequested();
}

final class HomeUnreadRefreshRequested extends HomeEvent {
  const HomeUnreadRefreshRequested();
}

final class HomeSpotlightRefreshRequested extends HomeEvent {
  const HomeSpotlightRefreshRequested();
}

/// A like or interest changed elsewhere (a listing, a profile page, another
/// device): read the featured member's interest state again.
final class HomeFeaturedInterestRefreshRequested extends HomeEvent {
  const HomeFeaturedInterestRefreshRequested();
}

final class HomeProfileRefreshRequested extends HomeEvent {
  const HomeProfileRefreshRequested();
}

/// The member likes (a girl's card) or shows interest in (a boy's card) an
/// online member, or takes it back.
final class HomeLikeToggled extends HomeEvent {
  const HomeLikeToggled(this.profile);

  final ActiveProfile profile;

  @override
  List<Object?> get props => [profile];
}

/// A girl sends or withdraws interest in today's featured member.
final class HomeFeaturedInterestToggled extends HomeEvent {
  const HomeFeaturedInterestToggled();
}
