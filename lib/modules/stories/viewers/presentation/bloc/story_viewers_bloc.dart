import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../domain/entities/story_viewer.dart';
import '../../../domain/usecases/get_story_viewers.dart';
import 'story_viewers_event.dart';
import 'story_viewers_state.dart';

/// Viewers of one of the member's own stories, paged in with a [Paginator].
class StoryViewersBloc extends Bloc<StoryViewersEvent, StoryViewersState> {
  StoryViewersBloc({required GetStoryViewers getViewers})
    : _getViewers = getViewers,
      super(const StoryViewersInitial()) {
    on<StoryViewersStarted>(_onStarted);
    on<StoryViewersRetried>(_onRetried);
    on<StoryViewersLoadMoreRequested>(_onLoadMore);
  }

  /// Page size of the viewers endpoint.
  static const perPage = 20;

  final GetStoryViewers _getViewers;
  final Paginator<StoryViewer, int> _viewers = Paginator<StoryViewer, int>(
    keyOf: (viewer) => viewer.id,
    perPage: perPage,
  );

  int? _storyId;

  StoryViewersLoaded _snapshot() => StoryViewersLoaded(
    items: _viewers.items,
    total: _viewers.total ?? _viewers.items.length,
    hasMore: _viewers.hasMore,
    loadingMore: _viewers.loadingMore,
    loadMoreFailure: _viewers.failure as Failure?,
  );

  Future<void> _onStarted(
    StoryViewersStarted event,
    Emitter<StoryViewersState> emit,
  ) {
    _storyId = event.storyId;
    return _load(emit);
  }

  Future<void> _onRetried(
    StoryViewersRetried event,
    Emitter<StoryViewersState> emit,
  ) => _load(emit);

  Future<void> _load(Emitter<StoryViewersState> emit) async {
    final id = _storyId;
    if (id == null) return;
    final generation = _viewers.reset();
    emit(const StoryViewersLoading());
    try {
      final page = await _getViewers(id);
      if (!_viewers.applyFirst(generation, page)) return;
      emit(_snapshot());
    } on Failure catch (failure) {
      if (generation != _viewers.generation) return;
      emit(StoryViewersFailure(failure));
    }
  }

  Future<void> _onLoadMore(
    StoryViewersLoadMoreRequested event,
    Emitter<StoryViewersState> emit,
  ) async {
    final id = _storyId;
    if (id == null || state is! StoryViewersLoaded) return;
    final request = _viewers.beginNext(retry: event.retry);
    if (request == null) return;
    emit(_snapshot());
    try {
      final page = await _getViewers(id, page: request.page);
      if (!_viewers.completeNext(request, page)) return;
      emit(_snapshot());
    } on Failure catch (failure) {
      if (!_viewers.failNext(request, failure)) return;
      emit(_snapshot());
    }
  }
}
