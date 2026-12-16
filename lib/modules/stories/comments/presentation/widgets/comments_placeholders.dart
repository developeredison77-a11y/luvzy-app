import '../../../domain/entities/story_comment.dart';

/// Layout-only content for the story comments loading skeleton: the page
/// draws its real rows with these comments and a `PageSkeleton` paints them as
/// bones. Nothing here is shown as content; it only gives the text the length
/// real text has.
abstract final class CommentsPlaceholders {
  static const _authors = ['Ananya', 'Meera Iyer', 'Kavya', 'Diya Shah'];
  static const _bodies = [
    'Beautiful picture, loved it!',
    'Where was this taken?',
    'So pretty, you look amazing',
    'Great vibes',
  ];

  /// The comment at [index].
  static StoryComment comment(int index) => StoryComment(
    id: -(index + 1),
    body: _bodies[index % _bodies.length],
    authorId: -(index + 1),
    authorName: _authors[index % _authors.length],
    canDelete: false,
    createdAt: DateTime.now().subtract(Duration(hours: 1 + index)),
  );
}
