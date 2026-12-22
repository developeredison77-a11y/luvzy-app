import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/stories_page.dart';
import '../../../domain/entities/story_activity.dart';

sealed class StoriesRailEvent extends Equatable {
  const StoriesRailEvent();

  @override
  List<Object?> get props => [];
}

/// The rail appeared: load settings, the feed and the member's own stories.
final class StoriesRailStarted extends StoriesRailEvent {
  const StoriesRailStarted();
}

final class StoriesRailRetried extends StoriesRailEvent {
  const StoriesRailRetried();
}

/// Reload quietly (pull to refresh or a realtime change). [done] completes
/// when the reload ended.
final class StoriesRailRefreshRequested extends StoriesRailEvent {
  const StoriesRailRefreshRequested({this.done});

  final Completer<void>? done;
}

/// The member picked the All Stories or Favourites chip: reload the feed from
/// the first page with that filter.
final class StoriesRailFilterChanged extends StoriesRailEvent {
  const StoriesRailFilterChanged(this.filter);

  final StoryFilter filter;

  @override
  List<Object?> get props => [filter];
}

/// The member scrolled near the end of the rail: load the next page.
final class StoriesRailMoreRequested extends StoriesRailEvent {
  const StoriesRailMoreRequested();
}

/// Something happened to a story elsewhere in the app (seen, deleted,
/// shared).
final class StoriesRailActivityReceived extends StoriesRailEvent {
  const StoriesRailActivityReceived(this.activity);

  final StoryActivity activity;

  @override
  List<Object?> get props => [activity];
}

/// The app came back to the foreground, or Home was tapped while showing:
/// check quickly whether stories were switched on or off meanwhile. Ignored
/// when the rail checked less than 30 seconds ago.
final class StoriesRailRecheckRequested extends StoriesRailEvent {
  const StoriesRailRecheckRequested();
}
