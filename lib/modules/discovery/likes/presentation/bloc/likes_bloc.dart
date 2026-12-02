import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../domain/usecases/get_likes_received.dart';
import '../../../domain/usecases/watch_discovery_changes.dart';
import 'likes_event.dart';
import 'likes_state.dart';

/// Members who liked the signed-in member or showed interest in them
/// (`GET /home/likes-received`), newest first, with search.
class LikesBloc extends Bloc<LikesEvent, LikesState> {
  LikesBloc({
    required GetLikesReceived getLikesReceived,
    required WatchDiscoveryChanges watchChanges,
  }) : _getLikesReceived = getLikesReceived,
       _watchChanges = watchChanges,
       super(const LikesInitial()) {
    on<LikesStarted>(_onStarted);
    on<LikesRetried>((event, emit) => _loadFirst(emit, _query));
    on<LikesRefreshRequested>(_onRefresh);
    on<LikesQueryChanged>(_onQuery);
    on<LikesLoadMoreRequested>(_onLoadMore);
    on<LikesMemberRemoved>(_onRemoved);
  }

  final GetLikesReceived _getLikesReceived;
  final WatchDiscoveryChanges _watchChanges;

  StreamSubscription<void>? _changes;
  String _query = '';
  bool _started = false;

  /// Bumped by every first-page load; older answers are dropped.
  int _generation = 0;

  Future<void> _onStarted(LikesStarted event, Emitter<LikesState> emit) async {
    if (_started) return;
    _started = true;
    _changes = _watchChanges().listen(
      (_) => add(const LikesRefreshRequested()),
    );
    await _loadFirst(emit, _query);
  }

  Future<void> _onRefresh(
    LikesRefreshRequested event,
    Emitter<LikesState> emit,
  ) async {
    try {
      if (_started) await _loadFirst(emit, _query);
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _onQuery(
    LikesQueryChanged event,
    Emitter<LikesState> emit,
  ) async {
    if (event.query.trim() == _query.trim() && state is LikesLoaded) return;
    _query = event.query;
    await _loadFirst(emit, _query);
  }

  /// Loads page one for [query]. A failed reload of the list that is on
  /// screen (same search) keeps it, as the website does.
  Future<void> _loadFirst(Emitter<LikesState> emit, String query) async {
    final generation = ++_generation;
    final before = state;
    final keepList =
        before is LikesLoaded && before.query.trim() == query.trim();
    if (!keepList) emit(LikesLoading(query: query));
    try {
      final page = await _getLikesReceived(query: query);
      if (generation != _generation) return;
      emit(
        LikesLoaded(
          items: page.items,
          currentPage: page.currentPage,
          lastPage: page.lastPage,
          total: page.total,
          query: query,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      if (keepList && !failure.profileIncomplete) {
        final current = state;
        if (current is LikesLoaded) {
          emit(
            LikesLoaded(
              items: current.items,
              currentPage: current.currentPage,
              lastPage: current.lastPage,
              total: current.total,
              query: query,
              loadFailure: failure,
            ),
          );
          return;
        }
      }
      emit(LikesFailure(failure: failure, query: query));
    }
  }

  Future<void> _onLoadMore(
    LikesLoadMoreRequested event,
    Emitter<LikesState> emit,
  ) async {
    final start = state;
    if (start is! LikesLoaded || start.loadingMore || !start.hasMore) return;
    final generation = _generation;
    emit(
      LikesLoaded(
        items: start.items,
        currentPage: start.currentPage,
        lastPage: start.lastPage,
        total: start.total,
        query: start.query,
        loadingMore: true,
      ),
    );
    try {
      final page = await _getLikesReceived(
        page: start.currentPage + 1,
        query: start.query,
      );
      final current = state;
      if (generation != _generation || current is! LikesLoaded) return;
      // A like that arrived meanwhile can shift pages; never list a member
      // twice.
      final known = {for (final item in current.items) item.profile.id};
      emit(
        LikesLoaded(
          items: [
            ...current.items,
            ...page.items.where((item) => !known.contains(item.profile.id)),
          ],
          currentPage: page.currentPage,
          lastPage: page.lastPage,
          total: page.total,
          query: current.query,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (generation != _generation || current is! LikesLoaded) return;
      emit(
        LikesLoaded(
          items: current.items,
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          total: current.total,
          query: current.query,
          loadFailure: failure,
        ),
      );
    }
  }

  void _onRemoved(LikesMemberRemoved event, Emitter<LikesState> emit) {
    final current = state;
    if (current is! LikesLoaded) return;
    emit(
      LikesLoaded(
        items: [
          for (final item in current.items)
            if (item.profile.id != event.memberId) item,
        ],
        currentPage: current.currentPage,
        lastPage: current.lastPage,
        total: current.total > 0 ? current.total - 1 : 0,
        query: current.query,
        loadingMore: current.loadingMore,
        loadFailure: current.loadFailure,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
