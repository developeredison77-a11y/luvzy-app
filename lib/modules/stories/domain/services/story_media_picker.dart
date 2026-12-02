import '../entities/story_media_file.dart';

/// Lets the member choose a photo or video from the device.
abstract class StoryMediaPicker {
  /// The chosen file, or null when the member backed out.
  Future<StoryMediaFile?> pick(StoryMediaKind kind);
}
