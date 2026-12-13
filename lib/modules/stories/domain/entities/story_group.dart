import 'package:equatable/equatable.dart';

import 'story.dart';
import 'story_author.dart';

/// Stories from one author, in the order they are played.
class StoryGroup extends Equatable {
  const StoryGroup({required this.author, required this.stories});

  /// Other members' stories grouped by author in play order. Favourite
  /// members come first; the server already puts unseen stories before
  /// seen ones. The member's own stories are left out.
  static List<StoryGroup> fromFeed(Iterable<Story> feed) {
    final byAuthor = <int, List<Story>>{};
    for (final story in feed) {
      if (story.isMine) continue;
      byAuthor.putIfAbsent(story.author.id, () => []).add(story);
    }
    final groups = [
      for (final stories in byAuthor.values)
        StoryGroup(author: stories.first.author, stories: stories),
    ];
    return [
      ...groups.where((group) => group.favourite),
      ...groups.where((group) => !group.favourite),
    ];
  }

  /// The member's own stories that are still visible or awaiting review,
  /// oldest first like everyone else's.
  static StoryGroup? ownLive(Iterable<Story> mine) {
    final live = [
      for (final story in mine)
        if (story.status == StoryStatus.approved ||
            story.status == StoryStatus.pending)
          story,
    ].reversed.toList(growable: false);
    return live.isEmpty
        ? null
        : StoryGroup(author: live.first.author, stories: live);
  }

  final StoryAuthor author;
  final List<Story> stories;

  /// Where playing starts, like Instagram: the first story not seen yet,
  /// or the first one when all were seen.
  Story get firstUnseen =>
      stories.firstWhere((story) => !story.viewed, orElse: () => stories.first);

  /// Every story of the group has been seen.
  bool get viewed => stories.every((story) => story.viewed);

  bool get favourite => stories.any((story) => story.isFavourite);

  @override
  List<Object?> get props => [author, stories];
}
