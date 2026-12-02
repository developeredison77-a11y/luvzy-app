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
    required this.lastPage,
    required this.total,
    this.loadingMore = false,
    this.loadMoreFailure,
    this.unblocking = const {},
  });

  final List<BlockedMember> items;
  final int lastPage;
  final int total;
  final bool loadingMore;

  /// The last "load more" failed (the button stays to retry).
  final Failure? loadMoreFailure;

  /// [BlockedMember.key]s whose unblock request is in flight.
  final Set<String> unblocking;

  /// Page the next "load more" asks for. Derived from how many members are
  /// held, so unblocking someone (which pulls later members forward) never
  /// makes a member fall between two pages.
  int get nextPage => items.length ~/ blockedPageSize + 1;

  bool get hasMore => nextPage <= lastPage && items.length < total;

  bool get isEmpty => items.isEmpty;

  @override
  List<Object?> get props => [
    items,
    lastPage,
    total,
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
    required super.lastPage,
    required super.total,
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
    required super.lastPage,
    required super.total,
    super.loadingMore,
    super.loadMoreFailure,
    super.unblocking,
  });

  final BlockedMember member;
  final Failure failure;

  @override
  List<Object?> get props => [...super.props, member, failure];
}
