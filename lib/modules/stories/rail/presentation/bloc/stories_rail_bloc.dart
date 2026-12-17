import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/stories_page.dart';
import '../../../domain/entities/story.dart';
import '../../../domain/entities/story_activity.dart';
import '../../../domain/entities/story_group.dart';
import '../../../domain/entities/story_settings.dart';
import '../../../domain/usecases/get_my_stories.dart';
import '../../../domain/usecases/get_story_feed.dart';
import '../../../domain/usecases/get_story_settings.dart';
import '../../../domain/usecases/watch_story_activity.dart';
import '../../../domain/usecases/watch_story_changes.dart';
import 'stories_rail_event.dart';
import 'stories_rail_state.dart';

/// The stories rail of the home page. The feed and the member's own stories
/// load side by side and fail on their own: a refused feed (profile
/// incomplete) still shows the member's own stories. Stories switched off by
/// the admin load empty so the home section hides. Website: home stories
/// strip.
class StoriesRailBloc extends Bloc<StoriesRailEvent, StoriesRailState> {
  StoriesRailBloc({
    required GetStoryFeed getFeed,
    required GetMyStories getMine,
    required GetStorySettings getSettings,
    required WatchStoryChanges watchChanges,
    required WatchStoryActivity watchActivity,
  }) : _getFeed = getFeed,
       _getMine = getMine,
       _getSettings = getSettings,
       _watchChanges = watchChanges,
       _watchActivity = watchActivity,
       super(const StoriesRailInitial()) {
    on<StoriesRailStarted>(_onStarted);
    on<StoriesRailRetried>((event, emit) => _load(emit, showLoading: true));
    on<StoriesRailRefreshRequested>(_onRefresh);
    on<StoriesRailFilterChanged>(_onFilter);
    on<StoriesRailMoreRequested>(_onMore);
    on<StoriesRailActivityReceived>(_onActivity);
  }

  final GetStoryFeed _getFeed;
  final GetMyStories _getMine;
  final GetStorySettings _getSettings;
  final WatchStoryChanges _watchChanges;
  final WatchStoryActivity _watchActivity;

  StreamSubscription<void>? _changes;
  StreamSubscription<StoryActivity>? _activity;
  bool _started = false;

  /// Bumped by every load; older answers are dropped.
  int _generation = 0;

  StorySettings _settings = const StorySettings();
  List<Story> _feed = const [];
  List<Story> _mine = const [];
  String? _cursor;
  StoryFilter _filter = StoryFilter.all;
  Failure? _feedFailure;

  Future<void> _onStarted(
    StoriesRailStarted event,
    Emitter<StoriesRailState> emit,
  ) async {
    if (_started) return;
    _started = true;
    _changes = _watchChanges().listen(
      (_) => add(const StoriesRailRefreshRequested()),
    );
    _activity = _watchActivity().listen(
      (activity) => add(StoriesRailActivityReceived(activity)),
    );
    await _load(emit, showLoading: true);
  }

  Future<void> _onFilter(
    StoriesRailFilterChanged event,
    Emitter<StoriesRailState> emit,
  ) async {
    if (!_started || event.filter == _filter) return;
    _filter = event.filter;
    _cursor = null;
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    StoriesRailRefreshRequested event,
    Emitter<StoriesRailState> emit,
  ) async {
    try {
      if (_started) {
        await _load(emit, showLoading: state is! StoriesRailLoaded);
      }
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  static Failure _asFailure(Object error) => Failure.from(error);

  Future<void> _load(
    Emitter<StoriesRailState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(StoriesRailLoading(filter: _filter));
    final settingsFuture = _getSettings().then<StorySettings?>(
      (settings) => settings,
      onError: (Object _) => null,
    );
    final results = await Future.wait<Object>([
      _getFeed(
        filter: _filter,
      ).then<Object>((page) => page, onError: _asFailure),
      _getMine().then<Object>((mine) => mine, onError: _asFailure),
    ]);
    final settings = await settingsFuture;
    if (generation != _generation) return;
    if (settings != null && !settings.enabled) {
      // Stories are switched off; the rail hides and a later settings
      // change reloads it.
      _settings = settings;
      _feed = const [];
      _mine = const [];
      _cursor = null;
      _feedFailure = null;
      emit(_loaded());
      return;
    }
    final feed = results[0];
    final mine = results[1];
    // A background reload that fails keeps what is on screen.
    final keep = state is StoriesRailLoaded;
    if (feed is Failure && mine is Failure) {
      if (keep) {
        // Stories switched back on still show even if both lists failed.
        final enabledChanged =
            settings != null && settings.enabled != _settings.enabled;
        if (settings != null) _settings = settings;
        // A load-more superseded by this reload must not stay stuck.
        final current = state;
        if (enabledChanged ||
            (current is StoriesRailLoaded && current.loadingMore)) {
          emit(_loaded());
        }
        return;
      }
      if (_isProfileRefusal(feed)) {
        _settings = settings ?? _settings;
        _feed = const [];
        _mine = const [];
        _cursor = null;
        _feedFailure = feed;
        emit(_loaded());
      } else {
        emit(StoriesRailFailure(feed));
      }
      return;
    }
    _settings = settings ?? _settings;
    if (feed is StoriesPage) {
      _feed = feed.items;
      _cursor = feed.nextCursor;
      _feedFailure = null;
    } else if (!keep) {
      _feed = const [];
      _cursor = null;
      _feedFailure = feed as Failure;
    }
    if (mine is List<Story>) {
      _mine = mine;
    } else if (!keep) {
      _mine = const [];
    }
    emit(_loaded());
  }

  static bool _isProfileRefusal(Failure failure) =>
      failure.kind == FailureKind.forbidden ||
      failure.kind == FailureKind.notFound;

  StoriesRailLoaded _loaded({bool loadingMore = false}) {
    final failure = _feedFailure;
    return StoriesRailLoaded(
      settings: _settings,
      groups: StoryGroup.fromFeed(_feed),
      own: StoryGroup.ownLive(_mine),
      nextCursor: _cursor,
      loadingMore: loadingMore,
      feedFailure: failure,
      profileIncomplete: failure != null && _isProfileRefusal(failure),
      filter: _filter,
    );
  }

  Future<void> _onMore(
    StoriesRailMoreRequested event,
    Emitter<StoriesRailState> emit,
  ) async {
    final start = state;
    final cursor = _cursor;
    if (start is! StoriesRailLoaded || cursor == null || start.loadingMore) {
      return;
    }
    final generation = _generation;
    emit(_loaded(loadingMore: true));
    try {
      final page = await _getFeed(filter: _filter, cursor: cursor);
      if (generation != _generation) return;
      final known = {for (final story in _feed) story.id};
      _feed = [
        ..._feed,
        ...page.items.where((story) => !known.contains(story.id)),
      ];
      _cursor = page.nextCursor;
    } on Failure {
      if (generation != _generation) return;
      // Stop paging; what is loaded stays.
      _cursor = null;
    }
    emit(_loaded());
  }

  Future<void> _onActivity(
    StoriesRailActivityReceived event,
    Emitter<StoriesRailState> emit,
  ) async {
    if (state is! StoriesRailLoaded) return;
    switch (event.activity) {
      case StoryViewed(:final storyId):
        _feed = [
          for (final story in _feed)
            story.id == storyId
                ? story.withEngagement(story.engagement.afterViewed())
                : story,
        ];
        emit(_loaded());
      case StoryDeleted(:final storyId):
        _feed = [
          for (final story in _feed)
            if (story.id != storyId) story,
        ];
        _mine = [
          for (final story in _mine)
            if (story.id != storyId) story,
        ];
        emit(_loaded());
        // A deleted story gives its upload back: Add story may return.
        try {
          final settings = await _getSettings();
          if (state is! StoriesRailLoaded) return;
          _settings = settings;
          emit(_loaded());
        } on Failure {
          // The next reload brings the count in.
        }
      case StoryPublished():
        // The new story, and one upload less left today.
        final settingsFuture = _getSettings().then<StorySettings?>(
          (settings) => settings,
          onError: (Object _) => null,
        );
        try {
          final mine = await _getMine();
          final settings = await settingsFuture;
          if (state is! StoriesRailLoaded) return;
          _mine = mine;
          _settings = settings ?? _settings;
          emit(_loaded());
        } on Failure {
          // The next reload brings the new story in.
        }
      case StoryCommentsChanged():
        break;
    }
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _activity?.cancel();
    return super.close();
  }
}
