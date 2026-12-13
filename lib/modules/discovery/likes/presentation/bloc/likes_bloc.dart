import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../domain/entities/member_presence.dart';
import '../../../domain/entities/received_like.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../domain/usecases/get_likes_received.dart';
import '../../../domain/usecases/watch_discovery_changes.dart';
import '../../../domain/usecases/watch_member_presence.dart';
import 'likes_event.dart';
import 'likes_state.dart';

/// Members who liked the signed-in member or showed interest in them
/// (`GET /home/likes-received`), newest first, with search. Pages load as the
/// reader scrolls; a [Paginator] keeps the rows, the page counter and the
/// stale-response guard.
class LikesBloc extends Bloc<LikesEvent, LikesState> {
  LikesBloc({
    required GetLikesReceived getLikesReceived,
    required WatchDiscoveryChanges watchChanges,
    required WatchMemberPresence watchPresence,
  }) : _getLikesReceived = getLikesReceived,
       _watchChanges = watchChanges,
       _watchPresence = watchPresence,
       super(const LikesInitial()) {
    on<LikesStarted>(_onStarted);
    on<LikesRetried>((event, emit) => _loadFirst(emit, _query));
    on<LikesRefreshRequested>(_onRefresh);
    on<LikesQueryChanged>(_onQuery);
    on<LikesLoadMoreRequested>((event, emit) => _loadNext(emit));
    on<LikesLoadMoreRetried>(_onLoadMoreRetried);
    on<LikesChangesArrived>(_onChangesArrived);
    on<LikesPresenceArrived>(_onPresence);
    on<LikesMemberRemoved>(_onRemoved);
  }

  final GetLikesReceived _getLikesReceived;
  final WatchDiscoveryChanges _watchChanges;
  final WatchMemberPresence _watchPresence;

  final _pager = Paginator<ReceivedLike, int>(
    keyOf: (like) => like.profile.id,
    perPage: GetLikesReceived.pageSize,
  );

  StreamSubscription<void>? _changes;
  StreamSubscription<List<MemberPresence>>? _presence;
  String _query = '';
  bool _started = false;

  /// Bumped by every first-page load; older answers are dropped.
  int _loadSeq = 0;

  Future<void> _onStarted(LikesStarted event, Emitter<LikesState> emit) async {
    if (_started) return;
    _started = true;
    _changes = _watchChanges().listen((_) => add(const LikesChangesArrived()));
    _presence = _watchPresence().listen(
      (changes) => add(LikesPresenceArrived(changes)),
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

  /// The footer's "Try again": the next page, or the reload that failed.
  Future<void> _onLoadMoreRetried(
    LikesLoadMoreRetried event,
    Emitter<LikesState> emit,
  ) {
    if (_pager.failureKind == PaginationFailureKind.refresh) {
      return _loadFirst(emit, _query);
    }
    return _loadNext(emit, retry: true);
  }

  LikesLoaded _loaded(String query) {
    final failure = _pager.failure;
    return LikesLoaded(
      items: _pager.items,
      total: _pager.total ?? _pager.length,
      hasMore: _pager.hasMore,
      query: query,
      loadingMore: _pager.loadingMore,
      loadFailure: failure is Failure ? failure : null,
    );
  }

  /// Restarts at page one for [query]. A reload of the list on screen (same
  /// search) keeps it visible and swaps it when the answer arrives; a failed
  /// reload keeps it, as the website does.
  Future<void> _loadFirst(Emitter<LikesState> emit, String query) async {
    final seq = ++_loadSeq;
    final before = state;
    final keepList =
        before is LikesLoaded && before.query.trim() == query.trim();
    final head = keepList ? _pager.beginHead(retry: true) : null;
    if (!keepList) {
      _pager.reset();
      emit(LikesLoading(query: query));
    }
    try {
      final page = await _getLikesReceived(query: query);
      if (seq != _loadSeq) return;
      _pager.applyFirst(_pager.reset(), page);
      emit(_loaded(query));
    } on Failure catch (failure) {
      if (seq != _loadSeq) return;
      if (head != null && !failure.profileIncomplete) {
        if (_pager.failRefresh(head, failure)) emit(_loaded(query));
        return;
      }
      _pager.reset();
      emit(LikesFailure(failure: failure, query: query));
    }
  }

  /// Loads the next page. Ignored while one is in flight, at the end of the
  /// list, and while a failure waits for its retry.
  Future<void> _loadNext(Emitter<LikesState> emit, {bool retry = false}) async {
    final start = state;
    if (start is! LikesLoaded) return;
    final request = _pager.beginNext(retry: retry);
    if (request == null) return;
    emit(_loaded(start.query));
    try {
      final page = await _getLikesReceived(
        page: request.page,
        query: start.query,
      );
      if (_pager.completeNext(request, page)) emit(_loaded(start.query));
    } on Failure catch (failure) {
      if (_pager.failNext(request, failure)) emit(_loaded(start.query));
    }
  }

  /// Realtime: merge a fresh page one into the head and keep what is loaded
  /// below it. A failed merge is silent.
  Future<void> _onChangesArrived(
    LikesChangesArrived event,
    Emitter<LikesState> emit,
  ) async {
    final start = state;
    if (start is! LikesLoaded) return;
    final head = _pager.beginHead();
    try {
      final page = await _getLikesReceived(query: start.query);
      if (_pager.completeHead(head, page)) emit(_loaded(start.query));
    } on Failure {
      _pager.failHead(head);
    }
  }

  /// A presence batch: set `online` on the loaded rows, wherever they are.
  /// Members who are not loaded are ignored.
  void _onPresence(LikesPresenceArrived event, Emitter<LikesState> emit) {
    final current = state;
    if (current is! LikesLoaded) return;
    final online = {
      for (final change in event.changes) change.id: change.online,
    };
    final patched = _pager.patchWhere(
      (like) {
        final now = online[like.profile.id];
        return now != null && now != like.profile.online;
      },
      (like) => ReceivedLike(
        profile: like.profile.withOnline(online[like.profile.id]!),
        likedYou: like.likedYou,
        interestedInYou: like.interestedInYou,
        likedBack: like.likedBack,
        receivedAt: like.receivedAt,
      ),
    );
    if (patched > 0) emit(_loaded(current.query));
  }

  void _onRemoved(LikesMemberRemoved event, Emitter<LikesState> emit) {
    final current = state;
    if (current is! LikesLoaded) return;
    // Blocking a member also drops them from the server's list.
    _pager.removeWhere((like) => like.profile.id == event.memberId);
    emit(_loaded(current.query));
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _presence?.cancel();
    return super.close();
  }
}
