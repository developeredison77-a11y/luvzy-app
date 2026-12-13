import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/host_rating.dart';

sealed class RatingsState extends Equatable {
  const RatingsState();

  @override
  List<Object?> get props => [];
}

final class RatingsInitial extends RatingsState {
  const RatingsInitial();
}

final class RatingsLoading extends RatingsState {
  const RatingsLoading();
}

/// Loading failed. A forbidden failure means the member is not a host.
final class RatingsFailure extends RatingsState {
  const RatingsFailure(this.failure);

  final Failure failure;

  bool get notHost => failure.kind == FailureKind.forbidden;

  @override
  List<Object?> get props => [failure];
}

final class RatingsLoaded extends RatingsState {
  const RatingsLoaded({
    required this.summary,
    required this.items,
    required this.hasMore,
    required this.loadingMore,
    this.moreFailure,
  });

  final RatingsSummary summary;
  final List<HostRating> items;
  final bool hasMore;
  final bool loadingMore;

  /// The latest failed "next page"; the rows already shown stay.
  final Failure? moreFailure;

  /// Whether scrolling near the end should ask for the next page.
  bool get canLoadMore => hasMore && !loadingMore && moreFailure == null;

  @override
  List<Object?> get props => [
    summary,
    items,
    hasMore,
    loadingMore,
    moreFailure,
  ];
}
