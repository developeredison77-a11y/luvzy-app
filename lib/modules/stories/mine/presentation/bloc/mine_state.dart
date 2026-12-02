import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/story.dart';

sealed class MineState extends Equatable {
  const MineState();

  @override
  List<Object?> get props => [];
}

final class MineInitial extends MineState {
  const MineInitial();
}

final class MineLoading extends MineState {
  const MineLoading();
}

final class MineFailure extends MineState {
  const MineFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The member's own stories, newest first.
class MineLoaded extends MineState {
  const MineLoaded({required this.stories, this.deleting = const {}});

  final List<Story> stories;

  /// Ids of stories whose delete request is in flight.
  final Set<int> deleting;

  @override
  List<Object?> get props => [stories, deleting];
}

/// A story was deleted.
final class MineStoryDeleted extends MineLoaded {
  MineStoryDeleted(MineLoaded from)
    : super(stories: from.stories, deleting: from.deleting);
}

/// Deleting a story failed.
final class MineDeleteFailed extends MineLoaded {
  MineDeleteFailed(MineLoaded from, {required this.failure})
    : super(stories: from.stories, deleting: from.deleting);

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
