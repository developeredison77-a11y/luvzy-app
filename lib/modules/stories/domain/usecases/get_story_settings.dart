import '../entities/story_settings.dart';
import '../repositories/stories_repository.dart';

/// What the server allows for stories: switches, eligibility and upload
/// limits.
class GetStorySettings {
  const GetStorySettings(this._repository);

  final StoriesRepository _repository;

  Future<StorySettings> call() => _repository.settings();
}
