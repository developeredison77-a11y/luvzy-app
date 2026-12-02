import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/story_activity.dart';
import '../../../domain/usecases/delete_story.dart';
import '../../../domain/usecases/get_my_stories.dart';
import '../../../domain/usecases/report_story_activity.dart';
import '../../../domain/usecases/watch_story_activity.dart';
import '../../../domain/usecases/watch_story_changes.dart';
import 'mine_event.dart';
import 'mine_state.dart';

/// The member's own stories with their status, and delete.
class MineBloc extends Bloc<MineEvent, MineState> {
  MineBloc({
    required GetMyStories getMine,
    required DeleteStory deleteStory,
    required WatchStoryChanges watchChanges,
    required WatchStoryActivity watchActivity,
    required ReportStoryActivity reportActivity,
  }) : _getMine = getMine,
       _deleteStory = deleteStory,
       _watchChanges = watchChanges,
       _watchActivity = watchActivity,
       _reportActivity = reportActivity,
       super(const MineInitial()) {
    on<MineStarted>(_onStarted);
    on<MineRetried>(_onRetried);
    on<MineRefreshRequested>(_onRefresh);
    on<MineDeleteRequested>(_onDelete);
  }

  final GetMyStories _getMine;
  final DeleteStory _deleteStory;
  final WatchStoryChanges _watchChanges;
  final WatchStoryActivity _watchActivity;
  final ReportStoryActivity _reportActivity;
  StreamSubscription<void>? _changes;
  StreamSubscription<StoryActivity>? _activity;

  /// Bumped by every load; older answers are dropped.
  int _generation = 0;

  Future<void> _onStarted(MineStarted event, Emitter<MineState> emit) async {
    await _changes?.cancel();
    await _activity?.cancel();
    _changes = _watchChanges().listen((_) => add(const MineRefreshRequested()));
    // A story shared elsewhere (the create page) shows up here.
    _activity = _watchActivity().listen((activity) {
      if (activity is StoryPublished) add(const MineRefreshRequested());
    });
    await _load(emit, showLoading: true);
  }

  Future<void> _onRetried(MineRetried event, Emitter<MineState> emit) =>
      _load(emit, showLoading: true);

  Future<void> _onRefresh(
    MineRefreshRequested event,
    Emitter<MineState> emit,
  ) async {
    try {
      await _load(emit, showLoading: state is! MineLoaded);
    } finally {
      event.done?.complete();
    }
  }

  /// A failed background reload keeps the list on screen.
  Future<void> _load(
    Emitter<MineState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const MineLoading());
    try {
      final stories = await _getMine();
      if (generation != _generation) return;
      final current = state;
      emit(
        MineLoaded(
          stories: stories,
          deleting: current is MineLoaded ? current.deleting : const {},
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      if (state is! MineLoaded) emit(MineFailure(failure));
    }
  }

  Future<void> _onDelete(
    MineDeleteRequested event,
    Emitter<MineState> emit,
  ) async {
    final start = state;
    final story = event.story;
    if (start is! MineLoaded || start.deleting.contains(story.id)) return;
    emit(
      MineLoaded(
        stories: start.stories,
        deleting: {...start.deleting, story.id},
      ),
    );
    try {
      await _deleteStory(story.id);
    } on Failure catch (failure) {
      final current = state;
      if (current is! MineLoaded) return;
      emit(
        MineDeleteFailed(
          MineLoaded(
            stories: current.stories,
            deleting: _without(current.deleting, story.id),
          ),
          failure: failure,
        ),
      );
      return;
    }
    _reportActivity(StoryDeleted(story.id));
    final current = state;
    if (current is! MineLoaded) return;
    emit(
      MineStoryDeleted(
        MineLoaded(
          stories: [
            for (final item in current.stories)
              if (item.id != story.id) item,
          ],
          deleting: _without(current.deleting, story.id),
        ),
      ),
    );
  }

  static Set<int> _without(Set<int> ids, int id) => {
    for (final item in ids)
      if (item != id) item,
  };

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _activity?.cancel();
    return super.close();
  }
}
