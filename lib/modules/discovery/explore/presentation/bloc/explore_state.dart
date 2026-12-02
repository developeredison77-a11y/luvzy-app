import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/member_profile.dart';

/// Every explore state knows the scope and filters it stands for, so the
/// page can show them while loading or after a failure.
sealed class ExploreState extends Equatable {
  const ExploreState({required this.scope, required this.filters});

  final ExploreScope scope;
  final ExploreFilters filters;

  @override
  List<Object?> get props => [scope, filters];
}

final class ExploreInitial extends ExploreState {
  const ExploreInitial({required super.scope, required super.filters});
}

final class ExploreLoading extends ExploreState {
  const ExploreLoading({required super.scope, required super.filters});
}

final class ExploreFailure extends ExploreState {
  const ExploreFailure({
    required this.failure,
    required super.scope,
    required super.filters,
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
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.cities,
    required this.interests,
    required this.viewerIsGirl,
    this.refreshing = false,
    this.loadingMore = false,
    this.loadMoreFailure,
    this.pending = const {},
  });

  final List<MemberProfile> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final List<String> cities;
  final List<String> interests;
  final bool viewerIsGirl;
  final bool refreshing;
  final bool loadingMore;

  /// Why the next page (or a background reload) failed; the list stays.
  final Failure? loadMoreFailure;

  /// Members whose interest is being withdrawn.
  final Set<int> pending;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [
    ...super.props,
    items,
    currentPage,
    lastPage,
    total,
    cities,
    interests,
    viewerIsGirl,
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
    required super.items,
    required super.currentPage,
    required super.lastPage,
    required super.total,
    required super.cities,
    required super.interests,
    required super.viewerIsGirl,
    super.pending,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
