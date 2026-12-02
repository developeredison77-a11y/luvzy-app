import '../repositories/stories_repository.dart';

/// Sets or clears (null) the member's reaction; returns the reaction count.
class ReactToStory {
  const ReactToStory(this._repository);

  final StoriesRepository _repository;

  Future<int> call(int storyId, String? reaction) =>
      _repository.react(storyId, reaction);
}
