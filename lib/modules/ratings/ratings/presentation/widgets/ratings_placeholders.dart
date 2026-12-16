import '../../../domain/entities/host_rating.dart';

/// Layout-only content for the ratings loading skeleton: the page draws its
/// real summary card and rows with these and a `PageSkeleton` paints them as
/// bones. Nothing here is shown as content; it only gives the text the length
/// real text has. The photo is null, so no request is made.
abstract final class RatingsPlaceholders {
  static const _names = ['Rahul Verma', 'Arjun', 'Vikram Singh', 'Karan'];
  static const _comments = [
    'Lovely conversation, very kind.',
    null,
    'Great talk, thank you!',
  ];

  static const summary = RatingsSummary(
    average: 4.6,
    total: 128,
    distribution: {5: 90, 4: 25, 3: 8, 2: 3, 1: 2},
  );

  /// The rating at [index]: every other one has a comment.
  static HostRating rating(int index) => HostRating(
    callId: -(index + 1),
    stars: 5 - index % 3,
    callType: index.isEven ? 'video' : 'audio',
    durationSeconds: 135,
    comment: _comments[index % _comments.length],
    createdAt: DateTime.now().subtract(Duration(hours: 5 + index * 9)),
    raterName: _names[index % _names.length],
  );
}
