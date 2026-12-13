import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/member_profile.dart';

/// Every explore state knows the scope and filters it stands for, so the
/// page can show them while loading or after a failure.
sealed class ExploreState extends Equatable {
  const ExploreState({
    required this.scope,
    required this.filters,
    this.viewerIsGirl = false,
  });

  final ExploreScope scope;
  final ExploreFilters filters;

  /// A girl browsing boys: the age and "Available for" filters are hidden.
  final bool viewerIsGirl;

  @override
  List<Object?> get props => [scope, filters, viewerIsGirl];
}

final class ExploreInitial extends ExploreState {
  const ExploreInitial({
    required super.scope,
    required super.filters,
    super.viewerIsGirl,
  });
}

final class ExploreLoading extends ExploreState {
  const ExploreLoading({
    required super.scope,
    required super.filters,
    super.viewerIsGirl,
  });
}

final class ExploreFailure extends ExploreState {
  const ExploreFailure({
    required this.failure,
    required super.scope,
    required super.filters,
    super.viewerIsGirl,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}

/// A page of members is on screen. [refreshing] is true while the list
/// restarts for new filters (the old list stays until the answer arrives).
final class ExploreLoaded extends ExploreState {
  const ExploreLoaded({
    required super.scope,
    required super.filters,
    super.viewerIsGirl,
    required this.items,
    required this.hasMore,
    required this.total,
    required this.cities,
    required this.interests,
    this.refreshing = false,
    this.loadingMore = false,
    this.loadMoreFailure,
    this.pending = const {},
  });

  final List<MemberProfile> items;

  /// Whether the server may have more pages after the loaded ones.
  final bool hasMore;
  final int total;
  final List<String> cities;
  final List<String> interests;
  final bool refreshing;
  final bool loadingMore;

  /// Why the next page (or a background reload) failed; the list stays.
  /// Auto-load pauses while it is set.
  final Failure? loadMoreFailure;

  /// Members whose interest is being withdrawn.
  final Set<int> pending;

  /// Whether scrolling near the end may ask for the next page.
  bool get canLoadMore =>
      hasMore && !loadingMore && !refreshing && loadMoreFailure == null;

  @override
  List<Object?> get props => [
    ...super.props,
    items,
    hasMore,
    total,
    cities,
    interests,
    refreshing,
    loadingMore,
    loadMoreFailure,
    pending,
  ];
}

/// Withdrawing interest in [member] failed; the list is unchanged.
final class ExploreActionFailed extends ExploreLoaded {
  const ExploreActionFailed({
    required this.failure,
    required super.scope,
    required super.filters,
    super.viewerIsGirl,
    required super.items,
    required super.hasMore,
    required super.total,
    required super.cities,
    required super.interests,
    super.refreshing,
    super.loadingMore,
    super.loadMoreFailure,
    super.pending,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}

/// Interest in [member] was sent or withdrawn (shown once as a toast).
/// [interested] is the state the server confirmed.
final class ExploreInterestChanged extends ExploreLoaded {
  const ExploreInterestChanged({
    required this.member,
    required this.interested,
    required super.scope,
    required super.filters,
    super.viewerIsGirl,
    required super.items,
    required super.hasMore,
    required super.total,
    required super.cities,
    required super.interests,
    super.refreshing,
    super.loadingMore,
    super.loadMoreFailure,
    super.pending,
  });

  final MemberProfile member;
  final bool interested;

  @override
  List<Object?> get props => [...super.props, member, interested];
}
