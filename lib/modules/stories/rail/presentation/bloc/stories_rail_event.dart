import 'dart:async';

import 'package:equatable/equatable.dart';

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
