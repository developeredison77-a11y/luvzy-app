import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/blocked_member.dart';

/// Members asked for per page.
const blockedPageSize = 20;

sealed class BlockedState extends Equatable {
  const BlockedState();

  @override
  List<Object?> get props => [];
}

final class BlockedInitial extends BlockedState {
  const BlockedInitial();
}

final class BlockedLoading extends BlockedState {
  const BlockedLoading();
}

/// The first page could not be loaded.
final class BlockedFailure extends BlockedState {
  const BlockedFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

class BlockedLoaded extends BlockedState {
  const BlockedLoaded({
    required this.items,
    required this.total,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreFailure,
    this.unblocking = const {},
  });

  final List<BlockedMember> items;
  final int total;

  /// The server has pages after the loaded ones.
  final bool hasMore;
  final bool loadingMore;

  /// The last next-page load failed; auto-load waits for "Try again".
  final Failure? loadMoreFailure;

  /// [BlockedMember.key]s whose unblock request is in flight.
  final Set<String> unblocking;

  bool get isEmpty => items.isEmpty;

  @override
  List<Object?> get props => [
    items,
    total,
    hasMore,
    loadingMore,
    loadMoreFailure,
    unblocking,
  ];
}

/// [member] was unblocked (shown once as a toast).
final class BlockedMemberUnblocked extends BlockedLoaded {
  const BlockedMemberUnblocked({
    required this.member,
    required super.items,
    required super.total,
    required super.hasMore,
    super.loadingMore,
    super.loadMoreFailure,
    super.unblocking,
  });

  final BlockedMember member;

  @override
  List<Object?> get props => [...super.props, member];
}

/// Unblocking [member] failed; the member stays listed.
final class BlockedUnblockFailed extends BlockedLoaded {
  const BlockedUnblockFailed({
    required this.member,
    required this.failure,
    required super.items,
    required super.total,
    required super.hasMore,
    super.loadingMore,
    super.loadMoreFailure,
    super.unblocking,
  });

  final BlockedMember member;
  final Failure failure;

  @override
  List<Object?> get props => [...super.props, member, failure];
}
