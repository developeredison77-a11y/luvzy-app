import 'package:equatable/equatable.dart';

sealed class StoryViewersEvent extends Equatable {
  const StoryViewersEvent();

  @override
  List<Object?> get props => [];
}

final class StoryViewersStarted extends StoryViewersEvent {
  const StoryViewersStarted(this.storyId);

  final int storyId;

  @override
  List<Object?> get props => [storyId];
}

/// Reload the first page after it failed.
final class StoryViewersRetried extends StoryViewersEvent {
  const StoryViewersRetried();
}

/// The next page of viewers (older ones). Ignored while one is in flight or
/// after a failure, unless [retry] is set.
final class StoryViewersLoadMoreRequested extends StoryViewersEvent {
  const StoryViewersLoadMoreRequested({this.retry = false});

  final bool retry;

  @override
  List<Object?> get props => [retry];
}
