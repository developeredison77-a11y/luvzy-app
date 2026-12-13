import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../domain/entities/host_rating.dart';
import '../../../domain/usecases/get_host_ratings.dart';
import '../../../domain/usecases/watch_ratings_changes.dart';
import 'ratings_event.dart';
import 'ratings_state.dart';

/// The host's ratings page: the server's totals and the paged list of what
/// members said, newest first. Follows realtime `earnings`, where a new
/// rating shows up.
class RatingsBloc extends Bloc<RatingsEvent, RatingsState> {
  RatingsBloc({
    required GetHostRatings getRatings,
    required WatchRatingsChanges watchChanges,
  }) : _getRatings = getRatings,
       _watchChanges = watchChanges,
       super(const RatingsInitial()) {
    on<RatingsStarted>(_onStarted);
    on<RatingsRetried>((event, emit) => _load(emit, showLoading: true));
    on<RatingsRefreshRequested>(_onRefresh);
    on<RatingsChanged>(_onChanged);
    on<RatingsMoreRequested>((event, emit) => _more(emit, retry: false));
    on<RatingsMoreRetried>((event, emit) => _more(emit, retry: true));
  }

  /// The page size the repository asks for.
  static const _perPage = 20;

  final GetHostRatings _getRatings;
  final WatchRatingsChanges _watchChanges;
  StreamSubscription<void>? _changes;
  int _generation = 0;

  RatingsSummary? _summary;
  final Paginator<HostRating, int> _list = Paginator(
    keyOf: (rating) => rating.callId,
    perPage: _perPage,
  );

  void _emitLoaded(Emitter<RatingsState> emit) {
    final summary = _summary;
    if (summary == null || isClosed) return;
    final error = _list.failure;
    emit(
      RatingsLoaded(
        summary: summary,
        items: _list.items,
        hasMore: _list.hasMore,
        loadingMore: _list.loadingMore,
        moreFailure:
            _list.failureKind == PaginationFailureKind.nextPage &&
                error is Failure
            ? error
            : null,
      ),
    );
  }

  Future<void> _onStarted(
    RatingsStarted event,
    Emitter<RatingsState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen((_) {
      if (!isClosed) add(const RatingsChanged());
    });
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    RatingsRefreshRequested event,
    Emitter<RatingsState> emit,
  ) async {
    try {
      await _load(emit, showLoading: state is! RatingsLoaded);
    } finally {
      event.done?.complete();
    }
  }

  /// Loads page 1 and starts the list over. The rows on screen stay until the
  /// fresh ones arrive.
  Future<void> _load(
    Emitter<RatingsState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) {
      _summary = null;
      emit(const RatingsLoading());
    }
    try {
      final page = await _getRatings();
      if (generation != _generation || isClosed) return;
      _summary = page.summary;
      _list.applyFirst(_list.reset(), page);
      _emitLoaded(emit);
    } on Failure catch (failure) {
      if (generation != _generation || isClosed) return;
      // A failed background refresh keeps what is on screen.
      if (state is! RatingsLoaded) emit(RatingsFailure(failure));
    }
  }

  /// Merges the newest page anchored (new ratings join at the top, the rows
  /// below stay) and takes the fresh totals.
  Future<void> _onChanged(
    RatingsChanged event,
    Emitter<RatingsState> emit,
  ) async {
    if (_summary == null) return;
    final request = _list.beginHead();
    try {
      final page = await _getRatings();
      if (!_list.completeHead(request, page)) return;
      _summary = page.summary;
    } on Failure {
      _list.failHead(request);
      return;
    }
    _emitLoaded(emit);
  }

  Future<void> _more(Emitter<RatingsState> emit, {required bool retry}) async {
    if (_summary == null) return;
    final request = _list.beginNext(retry: retry);
    if (request == null) return;
    _emitLoaded(emit);
    try {
      final page = await _getRatings(page: request.page);
      if (!_list.completeNext(request, page)) return;
    } on Failure catch (failure) {
      if (!_list.failNext(request, failure)) return;
    }
    _emitLoaded(emit);
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
