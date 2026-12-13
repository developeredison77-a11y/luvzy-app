import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/explore.dart';
import '../../../domain/entities/member_presence.dart';
import '../../../domain/entities/member_profile.dart';

sealed class ExploreEvent extends Equatable {
  const ExploreEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the first page and follow live changes. Ignored
/// when already started.
final class ExploreStarted extends ExploreEvent {
  const ExploreStarted();
}

final class ExploreRetried extends ExploreEvent {
  const ExploreRetried();
}

/// Pull-to-refresh. [done] completes when the reload
/// has finished.
final class ExploreRefreshRequested extends ExploreEvent {
  const ExploreRefreshRequested({this.done});

  final Completer<void>? done;
}

/// Search text or a filter changed; the list restarts at page one.
final class ExploreFiltersChanged extends ExploreEvent {
  const ExploreFiltersChanged(this.filters);

  final ExploreFilters filters;

  @override
  List<Object?> get props => [filters];
}

/// Explore's "Clear All": search, city, interest, age and actions reset and
/// "Online now" turns off, in one request. The sort choice stays.
final class ExploreFiltersCleared extends ExploreEvent {
  const ExploreFiltersCleared();
}

/// Explore's "Online now" switch: the scope changed.
final class ExploreScopeChanged extends ExploreEvent {
  const ExploreScopeChanged(this.scope);

  final ExploreScope scope;

  @override
  List<Object?> get props => [scope];
}

/// The list scrolled near its end. Ignored while a request is in flight, at
/// the end of the list, and while a failure is showing.
final class ExploreLoadMoreRequested extends ExploreEvent {
  const ExploreLoadMoreRequested();
}

/// The footer's "Try again": retries the next page, or the background reload
/// if that is what failed.
final class ExploreLoadMoreRetried extends ExploreEvent {
  const ExploreLoadMoreRetried();
}

/// A realtime change arrived: re-fetch page one and merge it into the top of
/// the loaded list. A failed merge is silent.
final class ExploreChangesArrived extends ExploreEvent {
  const ExploreChangesArrived();
}

/// The heart on a matches row: withdraw the like or interest; the member
/// leaves the list.
final class ExploreInterestWithdrawn extends ExploreEvent {
  const ExploreInterestWithdrawn(this.member);

  final MemberProfile member;

  @override
  List<Object?> get props => [member];
}

/// A member was blocked on their profile: drop them from the list.
final class ExploreMemberRemoved extends ExploreEvent {
  const ExploreMemberRemoved(this.memberId);

  final int memberId;

  @override
  List<Object?> get props => [memberId];
}

/// The Online now card's like / interest button: toggles it and keeps the
/// member in the list.
final class ExploreInterestToggled extends ExploreEvent {
  const ExploreInterestToggled(this.member);

  final MemberProfile member;

  @override
  List<Object?> get props => [member];
}

/// Members' presence changed: patch the loaded rows (an online-only list
/// drops members who went offline). Rows that are not loaded are ignored.
final class ExplorePresenceArrived extends ExploreEvent {
  const ExplorePresenceArrived(this.changes);

  final List<MemberPresence> changes;

  @override
  List<Object?> get props => [changes];
}
