import 'package:equatable/equatable.dart';

import 'story.dart';
import 'story_author.dart';

/// Stories from one author, in the order they are played.
class StoryGroup extends Equatable {
  const StoryGroup({required this.author, required this.stories});

  /// Other members' stories grouped by author in play order. Followed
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
      ...groups.where((group) => group.following),
      ...groups.where((group) => !group.following),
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

  /// Every story of the group has been seen.
  bool get viewed => stories.every((story) => story.viewed);

  bool get following => stories.any((story) => story.isFollowing);

  @override
  List<Object?> get props => [author, stories];
}
