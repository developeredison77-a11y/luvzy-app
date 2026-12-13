import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../domain/entities/blocked_member.dart';
import '../../../domain/usecases/get_blocked_members.dart';
import '../../../domain/usecases/unblock_member.dart';
import '../../../domain/usecases/watch_safety_changes.dart';
import 'blocked_event.dart';
import 'blocked_state.dart';

/// Members the signed-in member blocked, on LUVZY or for messages only.
/// Pages load as the reader scrolls; a [Paginator] keeps the rows, the page
/// counter (corrected when members are unblocked) and the stale-response
/// guard.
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
    on<BlockedLoadMoreRequested>((event, emit) => _loadNext(emit));
    on<BlockedLoadMoreRetried>((event, emit) => _loadNext(emit, retry: true));
    on<BlockedChangesArrived>(_onChangesArrived);
    on<BlockedUnblockRequested>(_onUnblock);
  }

  final GetBlockedMembers _getBlockedMembers;
  final UnblockMember _unblockMember;
  final WatchSafetyChanges _watchSafetyChanges;
  StreamSubscription<void>? _changes;

  final _pager = Paginator<BlockedMember, String>(
    keyOf: (member) => member.key,
    perPage: blockedPageSize,
  );

  /// Bumped by every first-page load; older answers are dropped.
  int _loadSeq = 0;

  Future<void> _onStarted(
    BlockedStarted event,
    Emitter<BlockedState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchSafetyChanges().listen(
      (_) => add(const BlockedChangesArrived()),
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
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  BlockedLoaded _loaded({Set<String>? unblocking}) {
    final failure = _pager.failure;
    final current = state;
    return BlockedLoaded(
      items: _pager.items,
      total: _pager.total ?? _pager.length,
      hasMore: _pager.hasMore,
      loadingMore: _pager.loadingMore,
      loadMoreFailure: failure is Failure ? failure : null,
      unblocking:
          unblocking ?? (current is BlockedLoaded ? current.unblocking : {}),
    );
  }

  /// Restarts at page one. A background reload keeps the list on screen and
  /// swaps it when the answer arrives; a failed one keeps it.
  Future<void> _loadFirst(
    Emitter<BlockedState> emit, {
    required bool showLoading,
  }) async {
    final seq = ++_loadSeq;
    if (showLoading) {
      _pager.reset();
      emit(const BlockedLoading());
    }
    try {
      final page = await _getBlockedMembers(perPage: blockedPageSize);
      if (seq != _loadSeq) return;
      _pager.applyFirst(_pager.reset(), page);
      emit(_loaded());
    } on Failure catch (failure) {
      if (seq != _loadSeq) return;
      // A failed background refresh keeps the list on screen.
      if (state is! BlockedLoaded) emit(BlockedFailure(failure));
    }
  }

  /// Loads the next page. Ignored while one is in flight, at the end of the
  /// list, and while a failure waits for its retry.
  Future<void> _loadNext(
    Emitter<BlockedState> emit, {
    bool retry = false,
  }) async {
    if (state is! BlockedLoaded) return;
    final request = _pager.beginNext(retry: retry);
    if (request == null) return;
    emit(_loaded());
    try {
      final page = await _getBlockedMembers(
        page: request.page,
        perPage: blockedPageSize,
      );
      if (_pager.completeNext(request, page)) emit(_loaded());
    } on Failure catch (failure) {
      if (_pager.failNext(request, failure)) emit(_loaded());
    }
  }

  /// Realtime: merge a fresh page one into the head and keep what is loaded
  /// below it. A failed merge is silent. Without a list on screen it loads
  /// the first page, as a refresh does.
  Future<void> _onChangesArrived(
    BlockedChangesArrived event,
    Emitter<BlockedState> emit,
  ) async {
    if (state is! BlockedLoaded) {
      await _loadFirst(emit, showLoading: true);
      return;
    }
    final head = _pager.beginHead();
    try {
      final page = await _getBlockedMembers(perPage: blockedPageSize);
      if (_pager.completeHead(head, page)) emit(_loaded());
    } on Failure {
      _pager.failHead(head);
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
    emit(_loaded(unblocking: {...start.unblocking, member.key}));
    try {
      await _unblockMember(member.id, scope: member.scope);
    } on Failure catch (failure) {
      final current = state;
      if (current is! BlockedLoaded) return;
      final next = _loaded(
        unblocking: _without(current.unblocking, member.key),
      );
      emit(
        BlockedUnblockFailed(
          member: member,
          failure: failure,
          items: next.items,
          total: next.total,
          hasMore: next.hasMore,
          loadingMore: next.loadingMore,
          loadMoreFailure: next.loadMoreFailure,
          unblocking: next.unblocking,
        ),
      );
      return;
    }
    final current = state;
    if (current is! BlockedLoaded) return;
    // The server's later pages shift up by one; the paginator corrects the
    // page it asks for next.
    _pager.removeWhere((item) => item.key == member.key);
    final loaded = _loaded(
      unblocking: _without(current.unblocking, member.key),
    );
    emit(
      BlockedMemberUnblocked(
        member: member,
        items: loaded.items,
        total: loaded.total,
        hasMore: loaded.hasMore,
        loadingMore: loaded.loadingMore,
        loadMoreFailure: loaded.loadMoreFailure,
        unblocking: loaded.unblocking,
      ),
    );
    // Everything held was unblocked but the server has more: reload.
    if (loaded.items.isEmpty && loaded.hasMore) {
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
