import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/story_viewer.dart';

sealed class StoryViewersState extends Equatable {
  const StoryViewersState();

  @override
  List<Object?> get props => [];
}

final class StoryViewersInitial extends StoryViewersState {
  const StoryViewersInitial();
}

final class StoryViewersLoading extends StoryViewersState {
  const StoryViewersLoading();
}

/// The first page could not be loaded.
final class StoryViewersFailure extends StoryViewersState {
  const StoryViewersFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// Viewers loaded so far (newest first) and the server's total.
final class StoryViewersLoaded extends StoryViewersState {
  const StoryViewersLoaded({
    required this.items,
    required this.total,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreFailure,
  });

  final List<StoryViewer> items;
  final int total;
  final bool hasMore;
  final bool loadingMore;

  /// Why the last page failed; the sheet shows an inline retry.
  final Failure? loadMoreFailure;

  @override
  List<Object?> get props => [
    items,
    total,
    hasMore,
    loadingMore,
    loadMoreFailure,
  ];
}
