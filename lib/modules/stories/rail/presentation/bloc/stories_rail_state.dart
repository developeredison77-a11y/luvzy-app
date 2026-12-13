import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/stories_page.dart';
import '../../../domain/entities/story_group.dart';
import '../../../domain/entities/story_settings.dart';

sealed class StoriesRailState extends Equatable {
  const StoriesRailState();

  @override
  List<Object?> get props => [];
}

final class StoriesRailInitial extends StoriesRailState {
  const StoriesRailInitial();
}

final class StoriesRailLoading extends StoriesRailState {
  const StoriesRailLoading({this.filter = StoryFilter.all});

  final StoryFilter filter;

  @override
  List<Object?> get props => [filter];
}

/// Neither the feed nor the member's own stories could be loaded.
final class StoriesRailFailure extends StoriesRailState {
  const StoriesRailFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The rail: other members' [groups] (favourites first), the member's [own]
/// live stories, and what the feed said when it could not be loaded.
final class StoriesRailLoaded extends StoriesRailState {
  const StoriesRailLoaded({
    required this.settings,
    required this.groups,
    required this.own,
    required this.nextCursor,
    required this.loadingMore,
    required this.feedFailure,
    required this.profileIncomplete,
    this.filter = StoryFilter.all,
  });

  final StorySettings settings;
  final List<StoryGroup> groups;

  /// The member's own live stories, null when there are none.
  final StoryGroup? own;
  final String? nextCursor;
  final bool loadingMore;

  /// Why the feed (but not the member's own stories) failed to load.
  final Failure? feedFailure;

  /// The server refused the feed because the profile lacks a date of birth
  /// or city.
  final bool profileIncomplete;

  /// The chip the feed was loaded with.
  final StoryFilter filter;

  @override
  List<Object?> get props => [
    settings,
    groups,
    own,
    nextCursor,
    loadingMore,
    feedFailure,
    profileIncomplete,
    filter,
  ];
}
