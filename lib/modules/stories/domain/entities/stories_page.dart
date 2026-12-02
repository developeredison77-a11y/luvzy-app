import 'package:equatable/equatable.dart';

import 'story.dart';

/// One page of `GET /home/stories` (cursor paginated).
class StoriesPage extends Equatable {
  const StoriesPage({required this.items, this.nextCursor});

  final List<Story> items;
  final String? nextCursor;

  @override
  List<Object?> get props => [items, nextCursor];
}

/// Whose stories the feed lists.
enum StoryFilter {
  all('all'),
  following('following');

  const StoryFilter(this.wireName);

  final String wireName;

  static StoryFilter fromWire(String? value) =>
      value == following.wireName ? following : all;
}
