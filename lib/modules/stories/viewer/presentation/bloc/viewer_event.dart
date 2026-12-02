import 'package:equatable/equatable.dart';

import '../../../domain/entities/stories_page.dart';
import '../../../domain/entities/story_report.dart';

sealed class ViewerEvent extends Equatable {
  const ViewerEvent();

  @override
  List<Object?> get props => [];
}

/// The viewer opened on story [storyId] (the member's own, or one from the
/// feed for [filter]).
final class ViewerStarted extends ViewerEvent {
  const ViewerStarted(this.storyId, {this.filter = StoryFilter.all});

  final int storyId;
  final StoryFilter filter;

  @override
  List<Object?> get props => [storyId, filter];
}

final class ViewerRetried extends ViewerEvent {
  const ViewerRetried();
}

/// Play the next story (or the next member's); closes after the last one.
final class ViewerNextRequested extends ViewerEvent {
  const ViewerNextRequested();
}

final class ViewerPreviousRequested extends ViewerEvent {
  const ViewerPreviousRequested();
}

/// React with [emoji]; reacting with the same emoji again removes it.
final class ViewerReactionRequested extends ViewerEvent {
  const ViewerReactionRequested(this.emoji);

  final String emoji;

  @override
  List<Object?> get props => [emoji];
}

/// Delete the story on screen (the member's own).
final class ViewerDeleteRequested extends ViewerEvent {
  const ViewerDeleteRequested();
}

final class ViewerReportRequested extends ViewerEvent {
  const ViewerReportRequested(this.category);

  final StoryReportCategory category;

  @override
  List<Object?> get props => [category];
}

/// Reload counts and reactions (a realtime change).
final class ViewerRefreshRequested extends ViewerEvent {
  const ViewerRefreshRequested();
}

/// Comments were added or removed on a story (reported by the comments
/// page).
final class ViewerCommentsChanged extends ViewerEvent {
  const ViewerCommentsChanged(this.storyId, this.delta);

  final int storyId;
  final int delta;

  @override
  List<Object?> get props => [storyId, delta];
}
