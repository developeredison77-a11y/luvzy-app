import '../../../domain/entities/story.dart';
import '../../../domain/entities/story_author.dart';

/// Layout-only content for the My stories loading skeleton: the page draws
/// its real rows with these stories and a `PageSkeleton` paints them as bones.
/// Nothing here is shown as content; it only gives the text the length real
/// text has.
abstract final class MinePlaceholders {
  static const _captions = [
    'Sunset at the beach',
    'Coffee time with friends',
    'Weekend trip to the hills',
  ];

  /// The story at [index]: live for a few hours.
  static Story story(int index) => Story(
    id: -(index + 1),
    author: const StoryAuthor(id: 0, name: 'You'),
    caption: _captions[index % _captions.length],
    mediaType: StoryMedia.image,
    mediaUrl: '',
    status: StoryStatus.approved,
    isMine: true,
    publishedAt: DateTime.now().subtract(Duration(hours: 2 + index)),
  );
}
