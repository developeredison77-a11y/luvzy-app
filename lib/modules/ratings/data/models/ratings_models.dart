import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/host_rating.dart';

/// Maps `/host/ratings` JSON to domain entities. Photos are re-rooted on the
/// API origin so authenticated media reach the same host as the API.
abstract final class RatingsModels {
  static HostRating rating(Object? json) {
    final map = asMap(json);
    final rater = map['rater'];
    final photo = rater is Map ? asStringOrNull(asMap(rater)['photo']) : null;
    return HostRating(
      callId: asInt(map['call_id']),
      stars: asInt(map['stars']),
      comment: asStringOrNull(map['comment']),
      createdAt: asDate(map['created_at']),
      callType: asString(map['call_type']),
      durationSeconds: asInt(map['duration_seconds']),
      raterName: rater is Map ? asStringOrNull(asMap(rater)['name']) : null,
      raterPhoto: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
    );
  }

  static RatingsSummary summary(Object? json) {
    final map = asMap(json);
    final distribution = asMap(map['distribution']);
    final average = map['average'];
    return RatingsSummary(
      average: average is num ? average.toDouble() : null,
      total: asInt(map['total']),
      distribution: {
        for (var stars = 1; stars <= 5; stars++)
          stars: asInt(distribution['$stars']),
      },
    );
  }

  static RatingsPage page(Map<String, Object?> response) {
    final meta = asMap(response['meta']);
    return RatingsPage(
      summary: summary(response['summary']),
      items: asList(
        response['data'],
      ).whereType<Map>().map(rating).toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asIntOrNull(meta['total']),
    );
  }
}
