import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/referral_summary.dart';

sealed class ReferralsState extends Equatable {
  const ReferralsState();

  @override
  List<Object?> get props => [];
}

final class ReferralsInitial extends ReferralsState {
  const ReferralsInitial();
}

final class ReferralsLoading extends ReferralsState {
  const ReferralsLoading();
}

/// Loading failed. A forbidden failure means the member is not a boy.
final class ReferralsFailure extends ReferralsState {
  const ReferralsFailure(this.failure);

  final Failure failure;

  bool get notBoy => failure.kind == FailureKind.forbidden;

  @override
  List<Object?> get props => [failure];
}

final class ReferralsLoaded extends ReferralsState {
  const ReferralsLoaded({
    required this.summary,
    required this.items,
    required this.hasMore,
    required this.loadingMore,
    this.moreFailure,
  });

  /// The newest answer: code, link, QR, totals and rewards.
  final ReferralSummary summary;
  final List<ReferredFriend> items;
  final bool hasMore;
  final bool loadingMore;

  /// The latest failed "next page"; the rows already shown stay.
  final Failure? moreFailure;

  /// Whether scrolling near the end should ask for the next page.
  bool get canLoadMore => hasMore && !loadingMore && moreFailure == null;

  @override
  List<Object?> get props => [
    summary,
    items,
    hasMore,
    loadingMore,
    moreFailure,
  ];
}
