import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';
import 'member_profile.dart';

/// Why a member is listed on the liked-you page.
enum LikeReason {
  mutualLike,
  mutualInterest,
  likedAndInterested,
  liked,
  interested,
}

/// A member who liked the signed-in member or showed interest in them
/// (`GET /home/likes-received`).
class ReceivedLike extends Equatable {
  const ReceivedLike({
    required this.profile,
    required this.likedYou,
    required this.interestedInYou,
    required this.likedBack,
    this.receivedAt,
  });

  final MemberProfile profile;
  final bool likedYou;
  final bool interestedInYou;

  /// The signed-in member liked them or showed interest in them too.
  final bool likedBack;

  /// When they last liked or showed interest.
  final DateTime? receivedAt;

  LikeReason get reason {
    if (likedBack) {
      return likedYou ? LikeReason.mutualLike : LikeReason.mutualInterest;
    }
    if (likedYou && interestedInYou) return LikeReason.likedAndInterested;
    return likedYou ? LikeReason.liked : LikeReason.interested;
  }

  @override
  List<Object?> get props => [
    profile,
    likedYou,
    interestedInYou,
    likedBack,
    receivedAt,
  ];
}

class ReceivedLikesPage extends Equatable implements Paged<ReceivedLike> {
  const ReceivedLikesPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  @override
  final List<ReceivedLike> items;
  @override
  final int currentPage;
  @override
  final int lastPage;
  @override
  final int total;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [items, currentPage, lastPage, total];
}
