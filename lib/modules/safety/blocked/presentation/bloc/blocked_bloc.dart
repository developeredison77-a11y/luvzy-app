import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/usecases/get_blocked_members.dart';
import '../../../domain/usecases/unblock_member.dart';
import '../../../domain/usecases/watch_safety_changes.dart';
import 'blocked_event.dart';
import 'blocked_state.dart';

/// Members the signed-in member blocked, on LUVZY or for messages only.
class BlockedBloc extends Bloc<BlockedEvent, BlockedState> {
  BlockedBloc({
    required GetBlockedMembers getBlockedMembers,
    required UnblockMember unblockMember,
    required WatchSafetyChanges watchSafetyChanges,
  }) : _getBlockedMembers = getBlockedMembers,
       _unblockMember = unblockMember,
       _watchSafetyChanges = watchSafetyChanges,
       super(const BlockedInitial()) {
    on<BlockedStarted>(_onStarted);
    on<BlockedRetried>(_onRetried);
    on<BlockedRefreshRequested>(_onRefresh);
    on<BlockedLoadMoreRequested>(_onLoadMore);
    on<BlockedUnblockRequested>(_onUnblock);
  }

  final GetBlockedMembers _getBlockedMembers;
  final UnblockMember _unblockMember;
  final WatchSafetyChanges _watchSafetyChanges;
  StreamSubscription<void>? _changes;

  /// Bumped by every first-page load; older answers are dropped.
  int _generation = 0;

  Future<void> _onStarted(
    BlockedStarted event,
    Emitter<BlockedState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchSafetyChanges().listen(
      (_) => add(const BlockedRefreshRequested()),
    );
    await _loadFirst(emit, showLoading: true);
  }

  Future<void> _onRetried(BlockedRetried event, Emitter<BlockedState> emit) =>
      _loadFirst(emit, showLoading: true);

  Future<void> _onRefresh(
    BlockedRefreshRequested event,
    Emitter<BlockedState> emit,
  ) async {
    try {
      await _loadFirst(emit, showLoading: state is! BlockedLoaded);
    } finally {
      event.done?.complete();
    }
  }

  Future<void> _loadFirst(
    Emitter<BlockedState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const BlockedLoading());
    try {
      final page = await _getBlockedMembers(perPage: blockedPageSize);
      if (generation != _generation) return;
      final current = state;
      emit(
        BlockedLoaded(
          items: page.items,
          lastPage: page.lastPage,
          total: page.total,
          unblocking: current is BlockedLoaded ? current.unblocking : const {},
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      // A failed background refresh keeps the list on screen.
      if (state is! BlockedLoaded) emit(BlockedFailure(failure));
    }
  }

  Future<void> _onLoadMore(
    BlockedLoadMoreRequested event,
    Emitter<BlockedState> emit,
  ) async {
    final start = state;
    if (start is! BlockedLoaded || start.loadingMore || !start.hasMore) return;
    final generation = _generation;
    emit(
      BlockedLoaded(
        items: start.items,
        lastPage: start.lastPage,
        total: start.total,
        loadingMore: true,
        unblocking: start.unblocking,
      ),
    );
    try {
      final page = await _getBlockedMembers(
        page: start.nextPage,
        perPage: blockedPageSize,
      );
      final current = state;
      if (generation != _generation || current is! BlockedLoaded) return;
      final known = {for (final item in current.items) item.key};
      emit(
        BlockedLoaded(
          items: [
            ...current.items,
            ...page.items.where((item) => !known.contains(item.key)),
          ],
          lastPage: page.lastPage,
          total: page.total,
          unblocking: current.unblocking,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (generation != _generation || current is! BlockedLoaded) return;
      emit(
        BlockedLoaded(
          items: current.items,
          lastPage: current.lastPage,
          total: current.total,
          loadMoreFailure: failure,
          unblocking: current.unblocking,
        ),
      );
    }
  }

  Future<void> _onUnblock(
    BlockedUnblockRequested event,
    Emitter<BlockedState> emit,
  ) async {
    final member = event.member;
    final start = state;
    if (start is! BlockedLoaded || start.unblocking.contains(member.key)) {
      return;
    }
    emit(
      BlockedLoaded(
        items: start.items,
        lastPage: start.lastPage,
        total: start.total,
        loadingMore: start.loadingMore,
        loadMoreFailure: start.loadMoreFailure,
        unblocking: {...start.unblocking, member.key},
      ),
    );
    try {
      await _unblockMember(member.id, scope: member.scope);
    } on Failure catch (failure) {
      final current = state;
      if (current is! BlockedLoaded) return;
      emit(
        BlockedUnblockFailed(
          member: member,
          failure: failure,
          items: current.items,
          lastPage: current.lastPage,
          total: current.total,
          loadingMore: current.loadingMore,
          loadMoreFailure: current.loadMoreFailure,
          unblocking: _without(current.unblocking, member.key),
        ),
      );
      return;
    }
    final current = state;
    if (current is! BlockedLoaded) return;
    final next = BlockedMemberUnblocked(
      member: member,
      items: [
        for (final item in current.items)
          if (item.key != member.key) item,
      ],
      lastPage: current.lastPage,
      total: current.total > 0 ? current.total - 1 : 0,
      loadingMore: current.loadingMore,
      loadMoreFailure: current.loadMoreFailure,
      unblocking: _without(current.unblocking, member.key),
    );
    emit(next);
    // Everything held was unblocked but the server has more: reload.
    if (next.items.isEmpty && next.hasMore) {
      add(const BlockedRefreshRequested());
    }
  }

  static Set<String> _without(Set<String> keys, String key) => {
    for (final item in keys)
      if (item != key) item,
  };

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
