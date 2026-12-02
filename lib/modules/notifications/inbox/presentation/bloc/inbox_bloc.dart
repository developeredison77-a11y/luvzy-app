import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/app_notification.dart';
import '../../../domain/usecases/get_notifications_page.dart';
import '../../../domain/usecases/mark_all_notifications_read.dart';
import '../../../domain/usecases/mark_notification_read.dart';
import '../../../domain/usecases/watch_notification_changes.dart';
import 'inbox_event.dart';
import 'inbox_state.dart';

/// The Notifications page: one tab at a time, paged. Loading more reloads
/// every page held (so a notification that moved between pages is neither
/// lost nor shown twice); a failed page keeps its own Retry.
class InboxBloc extends Bloc<InboxEvent, InboxState> {
  InboxBloc({
    required GetNotificationsPage getPage,
    required MarkNotificationRead markRead,
    required MarkAllNotificationsRead markAllRead,
    required WatchNotificationChanges watchChanges,
  }) : _getPage = getPage,
       _markRead = markRead,
       _markAllRead = markAllRead,
       _watchChanges = watchChanges,
       super(const InboxInitial()) {
    on<InboxStarted>(_onStarted);
    on<InboxCategorySelected>(_onCategorySelected);
    on<InboxRetried>(_onRetried);
    on<InboxLoadMoreRequested>(_onLoadMore);
    on<InboxPageRetried>(_onPageRetried);
    on<InboxRefreshRequested>(_onRefresh);
    on<InboxNotificationOpened>(_onOpened);
    on<InboxMarkAllReadRequested>(_onMarkAllRead);
  }

  final GetNotificationsPage _getPage;
  final MarkNotificationRead _markRead;
  final MarkAllNotificationsRead _markAllRead;
  final WatchNotificationChanges _watchChanges;
  StreamSubscription<void>? _changes;

  /// Bumped whenever the whole list is (re)loaded; older answers are
  /// dropped.
  int _generation = 0;

  Future<void> _onStarted(InboxStarted event, Emitter<InboxState> emit) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const InboxRefreshRequested()),
    );
    await _loadFirst(state.category, emit);
  }

  Future<void> _onCategorySelected(
    InboxCategorySelected event,
    Emitter<InboxState> emit,
  ) async {
    if (event.category == state.category && state is! InboxFailure) return;
    await _loadFirst(event.category, emit);
  }

  Future<void> _onRetried(InboxRetried event, Emitter<InboxState> emit) =>
      _loadFirst(state.category, emit);

  Future<void> _loadFirst(
    NotificationCategory category,
    Emitter<InboxState> emit,
  ) async {
    final generation = ++_generation;
    emit(InboxLoading(category));
    final slot = await _fetch(category, 1);
    if (generation != _generation) return;
    emit(switch (slot) {
      InboxPageFailed(:final failure) => InboxFailure(category, failure),
      _ => InboxLoaded(category, pages: [slot]),
    });
  }

  Future<void> _onLoadMore(
    InboxLoadMoreRequested event,
    Emitter<InboxState> emit,
  ) async {
    final current = state;
    if (current is! InboxLoaded || !current.canLoadMore) return;
    final generation = ++_generation;
    emit(
      InboxLoaded(
        current.category,
        pages: [...current.pages, const InboxPageLoading()],
        actionInProgress: current.actionInProgress,
      ),
    );
    final pages = await _fetchAll(current.category, current.pages.length + 1);
    if (generation != _generation) return;
    emit(_withPages(pages));
  }

  Future<void> _onPageRetried(
    InboxPageRetried event,
    Emitter<InboxState> emit,
  ) async {
    final current = state;
    final index = event.page - 1;
    if (current is! InboxLoaded ||
        index < 0 ||
        index >= current.pages.length ||
        current.pages[index] is! InboxPageFailed) {
      return;
    }
    final generation = _generation;
    emit(_withPages(_replace(current.pages, index, const InboxPageLoading())));
    final slot = await _fetch(current.category, event.page);
    final latest = state;
    if (generation != _generation ||
        latest is! InboxLoaded ||
        index >= latest.pages.length) {
      return;
    }
    emit(_withPages(_replace(latest.pages, index, slot)));
  }

  Future<void> _onRefresh(
    InboxRefreshRequested event,
    Emitter<InboxState> emit,
  ) async {
    try {
      final current = state;
      if (current is InboxLoaded) {
        await _reloadAll(current, emit);
      } else if (current is InboxFailure) {
        await _loadFirst(current.category, emit);
      }
    } finally {
      event.done?.complete();
    }
  }

  Future<void> _onOpened(
    InboxNotificationOpened event,
    Emitter<InboxState> emit,
  ) async {
    final current = state;
    if (!event.notification.isUnread ||
        current is! InboxLoaded ||
        current.actionInProgress) {
      return;
    }
    await _runAction(() => _markRead(event.notification.id), emit);
  }

  Future<void> _onMarkAllRead(
    InboxMarkAllReadRequested event,
    Emitter<InboxState> emit,
  ) async {
    final current = state;
    if (current is! InboxLoaded || current.actionInProgress) return;
    final done = await _runAction(_markAllRead.call, emit);
    final latest = state;
    if (done && latest is InboxLoaded) {
      emit(InboxAllMarkedRead(latest.category, pages: latest.pages));
    }
  }

  /// Runs a mark-read [action], then reloads every page. True when the
  /// action succeeded.
  Future<bool> _runAction(
    Future<void> Function() action,
    Emitter<InboxState> emit,
  ) async {
    final current = state as InboxLoaded;
    emit(
      InboxLoaded(
        current.category,
        pages: current.pages,
        actionInProgress: true,
      ),
    );
    try {
      await action();
    } on Failure catch (failure) {
      final latest = state;
      if (latest is InboxLoaded) {
        emit(
          InboxActionFailed(
            latest.category,
            pages: latest.pages,
            failure: failure,
          ),
        );
      }
      return false;
    }
    final latest = state;
    if (latest is InboxLoaded) await _reloadAll(latest, emit);
    return true;
  }

  Future<void> _reloadAll(InboxLoaded current, Emitter<InboxState> emit) async {
    final generation = ++_generation;
    final pages = await _fetchAll(current.category, current.pages.length);
    if (generation != _generation) return;
    emit(_withPages(pages));
  }

  /// [pages] in the current tab, keeping nothing else.
  InboxLoaded _withPages(List<InboxPageSlot> pages) =>
      InboxLoaded(state.category, pages: pages);

  Future<List<InboxPageSlot>> _fetchAll(
    NotificationCategory category,
    int count,
  ) => Future.wait([
    for (var page = 1; page <= count; page++) _fetch(category, page),
  ]);

  Future<InboxPageSlot> _fetch(NotificationCategory category, int page) async {
    try {
      return InboxPageLoaded(await _getPage(category: category, page: page));
    } on Failure catch (failure) {
      return InboxPageFailed(failure);
    }
  }

  static List<InboxPageSlot> _replace(
    List<InboxPageSlot> pages,
    int index,
    InboxPageSlot slot,
  ) => [for (var i = 0; i < pages.length; i++) i == index ? slot : pages[i]];

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
