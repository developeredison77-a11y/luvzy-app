import '../entities/stories_page.dart';
import '../repositories/stories_repository.dart';

/// One page of other members' stories (and the member's own live ones),
/// unseen first. Group them with `StoryGroup.fromFeed`.
class GetStoryFeed {
  const GetStoryFeed(this._repository);

  final StoriesRepository _repository;

  Future<StoriesPage> call({
    StoryFilter filter = StoryFilter.all,
    String? cursor,
  }) => _repository.feed(filter: filter, cursor: cursor);
}
