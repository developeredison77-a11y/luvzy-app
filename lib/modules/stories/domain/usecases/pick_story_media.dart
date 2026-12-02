import '../entities/story_media_file.dart';
import '../services/story_media_picker.dart';

/// Lets the member choose a photo or video; null when they backed out.
class PickStoryMedia {
  const PickStoryMedia(this._picker);

  final StoryMediaPicker _picker;

  Future<StoryMediaFile?> call(StoryMediaKind kind) => _picker.pick(kind);
}
