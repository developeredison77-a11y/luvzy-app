import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';

/// One rating a member gave the host after a call.
class HostRating extends Equatable {
  const HostRating({
    required this.callId,
    required this.stars,
    required this.callType,
    required this.durationSeconds,
    this.comment,
    this.createdAt,
    this.raterName,
    this.raterPhoto,
  });

  final int callId;

  /// 1-5.
  final int stars;
  final String? comment;
  final DateTime? createdAt;

  /// `video` or `audio`.
  final String callType;
  final int durationSeconds;

  /// Null when the server hides the rater.
  final String? raterName;
  final String? raterPhoto;

  @override
  List<Object?> get props => [
    callId,
    stars,
    comment,
    createdAt,
    callType,
    durationSeconds,
    raterName,
    raterPhoto,
  ];
}

/// The host's rating totals, as the server counts them.
class RatingsSummary extends Equatable {
  const RatingsSummary({
    required this.total,
    required this.distribution,
    this.average,
  });

  /// Null while there are no ratings.
  final double? average;
  final int total;

  /// Ratings per star count, keys 1-5.
  final Map<int, int> distribution;

  @override
  List<Object?> get props => [average, total, distribution];
}

/// One page of the host's ratings with the totals the server sent with it.
class RatingsPage extends Equatable implements Paged<HostRating> {
  const RatingsPage({
    required this.summary,
    required this.items,
    required this.currentPage,
    required this.lastPage,
    this.total,
  });

  final RatingsSummary summary;
  @override
  final List<HostRating> items;
  @override
  final int currentPage;
  @override
  final int lastPage;
  @override
  final int? total;

  @override
  List<Object?> get props => [summary, items, currentPage, lastPage, total];
}
