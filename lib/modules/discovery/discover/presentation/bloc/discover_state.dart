import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/member_profile.dart';

sealed class DiscoverState extends Equatable {
  const DiscoverState();

  @override
  List<Object?> get props => [];
}

final class DiscoverInitial extends DiscoverState {
  const DiscoverInitial();
}

final class DiscoverLoading extends DiscoverState {
  const DiscoverLoading();
}

final class DiscoverFailure extends DiscoverState {
  const DiscoverFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The deck: [items] minus the members passed in this visit.
final class DiscoverLoaded extends DiscoverState {
  const DiscoverLoaded({
    required this.items,
    required this.passed,
    required this.liked,
    required this.interested,
    required this.hasMore,
    required this.viewerIsGirl,
    this.loadingMore = false,
    this.pending = const {},
  });

  final List<MemberProfile> items;
  final Set<int> passed;

  /// Members the viewer liked / sent interest to (server state plus changes
  /// made here).
  final Set<int> liked;
  final Set<int> interested;
  final bool hasMore;
  final bool viewerIsGirl;
  final bool loadingMore;

  /// Members with a like or interest request in flight.
  final Set<int> pending;

  List<MemberProfile> get deck => [
    for (final item in items)
      if (!passed.contains(item.id)) item,
  ];

  @override
  List<Object?> get props => [
    items,
    passed,
    liked,
    interested,
    hasMore,
    viewerIsGirl,
    loadingMore,
    pending,
  ];
}

enum DiscoverNoticeKind {
  skipped,
  liked,
  alreadyLiked,
  interestSent,
  interestWithdrawn,
}

/// Something to tell the member after an action (shown once as a toast).
final class DiscoverNotice extends DiscoverLoaded {
  DiscoverNotice.of(
    DiscoverLoaded base,
    this.kind,
    this.memberName,
    this.serial,
  ) : super(
        items: base.items,
        passed: base.passed,
        liked: base.liked,
        interested: base.interested,
        hasMore: base.hasMore,
        viewerIsGirl: base.viewerIsGirl,
        loadingMore: base.loadingMore,
        pending: base.pending,
      );

  final DiscoverNoticeKind kind;
  final String memberName;

  /// Tells two identical notices in a row apart.
  final int serial;

  @override
  List<Object?> get props => [...super.props, kind, memberName, serial];
}

/// A like or interest request was refused.
final class DiscoverActionFailed extends DiscoverLoaded {
  DiscoverActionFailed.of(DiscoverLoaded base, this.failure)
    : super(
        items: base.items,
        passed: base.passed,
        liked: base.liked,
        interested: base.interested,
        hasMore: base.hasMore,
        viewerIsGirl: base.viewerIsGirl,
        loadingMore: base.loadingMore,
        pending: base.pending,
      );

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
