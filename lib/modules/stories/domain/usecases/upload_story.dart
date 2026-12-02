import '../entities/story_media_file.dart';
import '../repositories/stories_repository.dart';

class UploadStory {
  const UploadStory(this._repository);

  final StoriesRepository _repository;

  Future<StoryUploadResult> call(StoryMediaFile media, {String caption = ''}) =>
      _repository.upload(media, caption: caption);
}
