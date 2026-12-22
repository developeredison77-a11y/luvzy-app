import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/story.dart';
import '../../../domain/entities/story_group.dart';
import '../../../domain/entities/story_report.dart';
import '../../../domain/entities/story_settings.dart';

/// What a failed one-off action was.
enum ViewerAction { react, delete, report }

sealed class ViewerState extends Equatable {
  const ViewerState();

  @override
  List<Object?> get props => [];
}

final class ViewerInitial extends ViewerState {
  const ViewerInitial();
}

final class ViewerLoading extends ViewerState {
  const ViewerLoading();
}

/// The stories could not be loaded.
final class ViewerFailure extends ViewerState {
  const ViewerFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The story is gone (deleted, expired, hidden, or not visible to the
/// member).
final class ViewerUnavailable extends ViewerState {
  const ViewerUnavailable();
}

/// The admin switched stories off while the viewer was open: the page
/// closes and says so.
final class ViewerStoriesDisabled extends ViewerState {
  const ViewerStoriesDisabled();
}

/// The last story was played or deleted: the page closes.
final class ViewerFinished extends ViewerState {
  const ViewerFinished();
}

/// Stories playing: [groups] in play order, on [frame] of [groupIndex].
class ViewerReady extends ViewerState {
  const ViewerReady({
    required this.settings,
    required this.groups,
    required this.groupIndex,
    required this.frame,
  });

  final StorySettings settings;
  final List<StoryGroup> groups;
  final int groupIndex;
  final int frame;

  StoryGroup get group => groups[groupIndex];

  Story get story => group.stories[frame];

  /// The member is watching their own stories.
  bool get own => story.isMine;

  @override
  List<Object?> get props => [settings, groups, groupIndex, frame];
}

/// The member's reaction was saved ([removed] when it was taken back).
final class ViewerReacted extends ViewerReady {
  ViewerReacted(ViewerReady from, {required this.removed})
    : super(
        settings: from.settings,
        groups: from.groups,
        groupIndex: from.groupIndex,
        frame: from.frame,
      );

  final bool removed;

  @override
  List<Object?> get props => [...super.props, removed];
}

/// The member's own story was deleted.
final class ViewerStoryDeleted extends ViewerReady {
  ViewerStoryDeleted(ViewerReady from)
    : super(
        settings: from.settings,
        groups: from.groups,
        groupIndex: from.groupIndex,
        frame: from.frame,
      );
}

/// The story was reported; [result] says what the server did with it.
final class ViewerReported extends ViewerReady {
  ViewerReported(ViewerReady from, {required this.result})
    : super(
        settings: from.settings,
        groups: from.groups,
        groupIndex: from.groupIndex,
        frame: from.frame,
      );

  final StoryReportResult result;

  /// The member had already reported this story.
  bool get duplicate => result.duplicate;

  @override
  List<Object?> get props => [...super.props, result];
}

/// A reaction, delete or report failed.
final class ViewerActionFailed extends ViewerReady {
  ViewerActionFailed(
    ViewerReady from, {
    required this.action,
    required this.actionFailure,
  }) : super(
         settings: from.settings,
         groups: from.groups,
         groupIndex: from.groupIndex,
         frame: from.frame,
       );

  final ViewerAction action;
  final Failure actionFailure;

  @override
  List<Object?> get props => [...super.props, action, actionFailure];
}
