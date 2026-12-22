import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/stories_page.dart';
import '../../../domain/entities/story.dart';
import '../../../domain/entities/story_activity.dart';
import '../../../domain/entities/story_group.dart';
import '../../../domain/entities/story_settings.dart';
import '../../../domain/usecases/delete_story.dart';
import '../../../domain/usecases/get_my_stories.dart';
import '../../../domain/usecases/get_story_feed.dart';
import '../../../domain/usecases/get_story_settings.dart';
import '../../../domain/usecases/mark_story_viewed.dart';
import '../../../domain/usecases/react_to_story.dart';
import '../../../domain/usecases/report_story.dart';
import '../../../domain/usecases/report_story_activity.dart';
import '../../../domain/usecases/watch_story_activity.dart';
import '../../../domain/usecases/watch_story_changes.dart';
import 'viewer_event.dart';
import 'viewer_state.dart';

/// Plays stories: one member's after another, reactions, report, delete
/// (own). Which story is on screen lives here; the page only runs the
/// progress timer and the video. Website: story viewer.
class ViewerBloc extends Bloc<ViewerEvent, ViewerState> {
  ViewerBloc({
    required GetStorySettings getSettings,
    required GetStoryFeed getFeed,
    required GetMyStories getMine,
    required MarkStoryViewed markViewed,
    required ReactToStory reactToStory,
    required ReportStory reportStory,
    required DeleteStory deleteStory,
    required WatchStoryChanges watchChanges,
    required WatchStoryActivity watchActivity,
    required ReportStoryActivity reportActivity,
  }) : _getSettings = getSettings,
       _getFeed = getFeed,
       _getMine = getMine,
       _markViewed = markViewed,
       _react = reactToStory,
       _report = reportStory,
       _delete = deleteStory,
       _watchChanges = watchChanges,
       _watchActivity = watchActivity,
       _reportActivity = reportActivity,
       super(const ViewerInitial()) {
    on<ViewerStarted>(_onStarted);
    on<ViewerRetried>(_onRetried);
    on<ViewerNextRequested>(_onNext);
    on<ViewerPreviousRequested>(_onPrevious);
    on<ViewerReactionRequested>(_onReaction);
    on<ViewerDeleteRequested>(_onDelete);
    on<ViewerReportRequested>(_onReport);
    on<ViewerRefreshRequested>(_onRefresh);
    on<ViewerCommentsChanged>(_onCommentsChanged);
  }

  /// Feed pages searched for the story the viewer opened on.
  static const _maxFeedPages = 5;

  final GetStorySettings _getSettings;
  final GetStoryFeed _getFeed;
  final GetMyStories _getMine;
  final MarkStoryViewed _markViewed;
  final ReactToStory _react;
  final ReportStory _report;
  final DeleteStory _delete;
  final WatchStoryChanges _watchChanges;
  final WatchStoryActivity _watchActivity;
  final ReportStoryActivity _reportActivity;

  StreamSubscription<void>? _changes;
  StreamSubscription<StoryActivity>? _activity;
  ViewerStarted? _start;
  bool _reacting = false;
  bool _refreshing = false;
  final _viewedSent = <int>{};

  Future<void> _onStarted(
    ViewerStarted event,
    Emitter<ViewerState> emit,
  ) async {
    _start = event;
    await _changes?.cancel();
    await _activity?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const ViewerRefreshRequested()),
    );
    _activity = _watchActivity().listen((activity) {
      if (activity is StoryCommentsChanged) {
        add(ViewerCommentsChanged(activity.storyId, activity.delta));
      }
    });
    await _load(emit);
  }

  Future<void> _onRetried(ViewerRetried event, Emitter<ViewerState> emit) =>
      _load(emit);

  Future<void> _load(Emitter<ViewerState> emit) async {
    final start = _start;
    if (start == null) return;
    emit(const ViewerLoading());
    final settingsFuture = _getSettings().then<StorySettings?>(
      (settings) => settings,
      onError: (Object _) => null,
    );
    final results = await Future.wait<Object?>([
      _getFeed(
        filter: start.filter,
      ).then<Object?>((page) => page, onError: (Object error) => error),
      _getMine().then<Object?>(
        (mine) => mine,
        onError: (Object error) => error,
      ),
    ]);
    final settings = await settingsFuture ?? const StorySettings();
    final feed = results[0];
    final mine = results[1];
    if (feed is Failure && mine is Failure) {
      emit(ViewerFailure(feed));
      return;
    }
    final own = mine is List<Story> ? StoryGroup.ownLive(mine) : null;
    var feedItems = feed is StoriesPage ? feed.items : const <Story>[];
    var cursor = feed is StoriesPage ? feed.nextCursor : null;

    List<StoryGroup>? groups;
    var groupIndex = 0;
    var frame = 0;
    if (own != null) {
      final index = own.stories.indexWhere(
        (story) => story.id == start.storyId,
      );
      if (index >= 0) {
        groups = [own];
        frame = index;
      }
    }
    if (groups == null) {
      var found = _locate(StoryGroup.fromFeed(feedItems), start.storyId);
      var pages = 1;
      while (found == null && cursor != null && pages < _maxFeedPages) {
        try {
          final next = await _getFeed(filter: start.filter, cursor: cursor);
          feedItems = [...feedItems, ...next.items];
          cursor = next.nextCursor;
        } on Failure {
          break;
        }
        pages++;
        found = _locate(StoryGroup.fromFeed(feedItems), start.storyId);
      }
      if (found == null) {
        if (feed is Failure) {
          emit(ViewerFailure(feed));
        } else {
          emit(const ViewerUnavailable());
        }
        return;
      }
      groups = StoryGroup.fromFeed(feedItems);
      groupIndex = found.$1;
      frame = found.$2;
    }
    final ready = ViewerReady(
      settings: settings,
      groups: groups,
      groupIndex: groupIndex,
      frame: frame,
    );
    emit(ready);
    _enter(ready.story);
  }

  /// The group and frame of story [id] in [groups], or null.
  (int, int)? _locate(List<StoryGroup> groups, int id) {
    for (var g = 0; g < groups.length; g++) {
      final f = groups[g].stories.indexWhere((story) => story.id == id);
      if (f >= 0) return (g, f);
    }
    return null;
  }

  /// A story came on screen: tell the server the member saw it (once).
  void _enter(Story story) {
    if (story.isMine || _viewedSent.contains(story.id)) return;
    _viewedSent.add(story.id);
    unawaited(
      _markViewed(story.id).then<void>(
        (_) {
          if (!isClosed) _reportActivity(StoryViewed(story.id));
        },
        // A missed view only means the ring stays highlighted next time.
        onError: (Object _) {},
      ),
    );
  }

  void _onNext(ViewerNextRequested event, Emitter<ViewerState> emit) {
    final current = state;
    if (current is! ViewerReady) return;
    if (current.frame + 1 < current.group.stories.length) {
      _show(emit, current, current.groupIndex, current.frame + 1);
    } else if (current.groupIndex + 1 < current.groups.length) {
      _show(emit, current, current.groupIndex + 1, 0);
    } else {
      emit(const ViewerFinished());
    }
  }

  void _onPrevious(ViewerPreviousRequested event, Emitter<ViewerState> emit) {
    final current = state;
    if (current is! ViewerReady) return;
    if (current.frame > 0) {
      _show(emit, current, current.groupIndex, current.frame - 1);
    } else if (current.groupIndex > 0) {
      final previous = current.groups[current.groupIndex - 1];
      _show(emit, current, current.groupIndex - 1, previous.stories.length - 1);
    }
  }

  void _show(
    Emitter<ViewerState> emit,
    ViewerReady from,
    int groupIndex,
    int frame,
  ) {
    final next = ViewerReady(
      settings: from.settings,
      groups: from.groups,
      groupIndex: groupIndex,
      frame: frame,
    );
    emit(next);
    _enter(next.story);
  }

  Future<void> _onReaction(
    ViewerReactionRequested event,
    Emitter<ViewerState> emit,
  ) async {
    final start = state;
    if (start is! ViewerReady ||
        _reacting ||
        !start.settings.reactionsEnabled) {
      return;
    }
    _reacting = true;
    final story = start.story;
    final previous = story.reaction;
    final next = previous == event.emoji ? null : event.emoji;
    try {
      emit(
        _patched(
          start,
          story.id,
          (s) => s.withEngagement(s.engagement.afterReaction(next)),
        ),
      );
      try {
        final count = await _react(story.id, next);
        final current = state;
        if (current is! ViewerReady) return;
        emit(
          ViewerReacted(
            _patched(
              current,
              story.id,
              (s) => s.withEngagement(s.engagement.withReactionCount(count)),
            ),
            removed: next == null,
          ),
        );
      } on Failure catch (failure) {
        final current = state;
        if (current is! ViewerReady) return;
        emit(
          ViewerActionFailed(
            _patched(
              current,
              story.id,
              (s) => s.withEngagement(s.engagement.afterReaction(previous)),
            ),
            action: ViewerAction.react,
            actionFailure: failure,
          ),
        );
      }
    } finally {
      _reacting = false;
    }
  }

  Future<void> _onDelete(
    ViewerDeleteRequested event,
    Emitter<ViewerState> emit,
  ) async {
    final start = state;
    if (start is! ViewerReady || !start.own) return;
    final story = start.story;
    try {
      await _delete(story.id);
    } on Failure catch (failure) {
      emit(
        ViewerActionFailed(
          start,
          action: ViewerAction.delete,
          actionFailure: failure,
        ),
      );
      return;
    }
    _reportActivity(StoryDeleted(story.id));
    final current = state;
    if (current is! ViewerReady) return;
    final stories = [
      for (final item in current.group.stories)
        if (item.id != story.id) item,
    ];
    if (stories.isEmpty) {
      emit(const ViewerFinished());
      return;
    }
    final group = StoryGroup(author: current.group.author, stories: stories);
    final groups = [...current.groups]..[current.groupIndex] = group;
    final frame = current.frame >= stories.length
        ? stories.length - 1
        : current.frame;
    final ready = ViewerReady(
      settings: current.settings,
      groups: groups,
      groupIndex: current.groupIndex,
      frame: frame,
    );
    emit(ViewerStoryDeleted(ready));
    _enter(ready.story);
  }

  Future<void> _onReport(
    ViewerReportRequested event,
    Emitter<ViewerState> emit,
  ) async {
    final start = state;
    if (start is! ViewerReady || start.own) return;
    try {
      final result = await _report(start.story.id, event.category);
      final current = state;
      if (current is! ViewerReady) return;
      emit(ViewerReported(current, result: result));
    } on Failure catch (failure) {
      final current = state;
      if (current is! ViewerReady) return;
      emit(
        ViewerActionFailed(
          current,
          action: ViewerAction.report,
          actionFailure: failure,
        ),
      );
    }
  }

  /// New counts and reactions for the stories held (a realtime change).
  Future<void> _onRefresh(
    ViewerRefreshRequested event,
    Emitter<ViewerState> emit,
  ) async {
    final start = state;
    final request = _start;
    if (start is! ViewerReady || request == null || _refreshing) return;
    _refreshing = true;
    try {
      // Settings are read too: a refresh is how the viewer learns that
      // stories were switched off (settings error: unknown).
      final settingsFuture = _getSettings().then<StorySettings?>(
        (settings) => settings,
        onError: (Object _) => null,
      );
      final List<Object?> results;
      try {
        results = await Future.wait<Object?>([
          _getFeed(filter: request.filter).then<Object?>((page) => page.items),
          _getMine().then<Object?>((mine) => mine),
        ]);
      } on Failure catch (failure) {
        final current = state;
        if (!isClosed &&
            current is ViewerReady &&
            failure.code == 'stories_disabled') {
          emit(const ViewerStoriesDisabled());
        }
        return;
      }
      final settings = await settingsFuture;
      final current = state;
      if (isClosed || current is! ViewerReady) return;
      if (settings != null && !settings.enabled) {
        emit(const ViewerStoriesDisabled());
        return;
      }
      final fresh = {
        for (final list in results)
          for (final story in list! as List<Story>) story.id: story,
      };
      final groups = [
        for (final group in current.groups)
          StoryGroup(
            author: group.author,
            stories: [
              for (final story in group.stories)
                fresh[story.id] == null
                    ? story
                    : story.withEngagement(
                        story.viewed || _viewedSent.contains(story.id)
                            ? fresh[story.id]!.engagement.afterViewed()
                            : fresh[story.id]!.engagement,
                      ),
            ],
          ),
      ];
      emit(
        ViewerReady(
          settings: current.settings,
          groups: groups,
          groupIndex: current.groupIndex,
          frame: current.frame,
        ),
      );
    } on Failure {
      // Refreshing is best effort.
    } finally {
      _refreshing = false;
    }
  }

  void _onCommentsChanged(
    ViewerCommentsChanged event,
    Emitter<ViewerState> emit,
  ) {
    final current = state;
    if (current is! ViewerReady) return;
    emit(
      _patched(
        current,
        event.storyId,
        (s) => s.withEngagement(s.engagement.afterCommentsChanged(event.delta)),
      ),
    );
  }

  /// [from] with story [id] replaced by [change] of it.
  ViewerReady _patched(
    ViewerReady from,
    int id,
    Story Function(Story story) change,
  ) => ViewerReady(
    settings: from.settings,
    groups: [
      for (final group in from.groups)
        StoryGroup(
          author: group.author,
          stories: [
            for (final story in group.stories)
              story.id == id ? change(story) : story,
          ],
        ),
    ],
    groupIndex: from.groupIndex,
    frame: from.frame,
  );

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _activity?.cancel();
    return super.close();
  }
}
