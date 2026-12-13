import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../../../core/push/notification_links.dart';
import '../../../domain/entities/app_notification.dart';
import '../../../domain/repositories/notifications_repository.dart'
    show NotificationEngagement;
import '../../../domain/usecases/get_notifications_page.dart';
import '../../../domain/usecases/mark_all_notifications_read.dart';
import '../../../domain/usecases/mark_notification_read.dart';
import '../../../domain/usecases/report_notification_engagement.dart';
import '../../../domain/usecases/watch_notification_changes.dart';
import 'inbox_event.dart';
import 'inbox_state.dart';

/// The Notifications page: one tab at a time. Pages load as the reader
/// scrolls; a [Paginator] keeps the rows, the page counter and the
/// stale-response guard. A realtime change merges a fresh first page into the
/// head; marking read patches the loaded rows in place.
class InboxBloc extends Bloc<InboxEvent, InboxState> {
  InboxBloc({
    required GetNotificationsPage getPage,
    required MarkNotificationRead markRead,
    required MarkAllNotificationsRead markAllRead,
    required ReportNotificationEngagement reportEngagement,
    required WatchNotificationChanges watchChanges,
  }) : _getPage = getPage,
       _markRead = markRead,
       _markAllRead = markAllRead,
       _reportEngagement = reportEngagement,
       _watchChanges = watchChanges,
       super(const InboxInitial()) {
    on<InboxStarted>(_onStarted);
    on<InboxCategorySelected>(_onCategorySelected);
    on<InboxRetried>(_onRetried);
    on<InboxLoadMoreRequested>((event, emit) => _loadNext(emit));
    on<InboxLoadMoreRetried>((event, emit) => _loadNext(emit, retry: true));
    on<InboxRefreshRequested>(_onRefresh);
    on<InboxNotificationOpened>(_onOpened);
    on<InboxMarkAllReadRequested>(_onMarkAllRead);
  }

  final GetNotificationsPage _getPage;
  final MarkNotificationRead _markRead;
  final MarkAllNotificationsRead _markAllRead;
  final ReportNotificationEngagement _reportEngagement;
  final WatchNotificationChanges _watchChanges;
  StreamSubscription<void>? _changes;

  final _pager = Paginator<AppNotification, int>(
    keyOf: (item) => item.id,
    perPage: notificationsPageSize,
  );

  /// Unread notifications in the whole inbox, from the newest first page.
  int? _unread;

  /// Bumped whenever the first page is (re)loaded; older answers are
  /// dropped.
  int _loadSeq = 0;

  Future<void> _onStarted(InboxStarted event, Emitter<InboxState> emit) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const InboxRefreshRequested()),
    );
    await _loadFirst(state.category, emit);
    await _markAllReadOnOpen(emit);
  }

  /// Opening the page reads everything, like tapping "Mark all read" but
  /// without its toast: the server clears the unread count, which resets the
  /// bell badge everywhere through the realtime update. A failure is silent;
  /// the button stays for a manual retry.
  Future<void> _markAllReadOnOpen(Emitter<InboxState> emit) async {
    final current = state;
    if (current is! InboxLoaded || current.unreadCount == 0) return;
    final seq = _loadSeq;
    try {
      await _markAllRead();
    } on Failure {
      return;
    }
    final latest = state;
    if (seq != _loadSeq || latest is! InboxLoaded) return;
    final now = DateTime.now();
    _pager.patchWhere((item) => item.isUnread, (item) => _read(item, now));
    _unread = 0;
    emit(_loaded(latest.category, busy: latest.actionInProgress));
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
    final seq = ++_loadSeq;
    final generation = _pager.reset();
    _unread = null;
    emit(InboxLoading(category));
    try {
      final page = await _getPage(category: category, page: 1);
      if (seq != _loadSeq || !_pager.applyFirst(generation, page)) return;
      _unread = page.unreadCount;
      emit(_loaded(category));
    } on Failure catch (failure) {
      if (seq != _loadSeq) return;
      emit(InboxFailure(category, failure));
    }
  }

  InboxLoaded _loaded(NotificationCategory category, {bool busy = false}) {
    final failure = _pager.failure;
    return InboxLoaded(
      category,
      items: _pager.items,
      unreadCount: _unread ?? _pager.items.where((n) => n.isUnread).length,
      hasMore: _pager.hasMore,
      loadingMore: _pager.loadingMore,
      loadMoreFailure: failure is Failure ? failure : null,
      actionInProgress: busy,
    );
  }

  bool _busy() {
    final current = state;
    return current is InboxLoaded && current.actionInProgress;
  }

  /// Loads the next page. Ignored while one is in flight, at the end of the
  /// list, and while a failure waits for its retry.
  Future<void> _loadNext(Emitter<InboxState> emit, {bool retry = false}) async {
    final current = state;
    if (current is! InboxLoaded) return;
    final category = current.category;
    final request = _pager.beginNext(retry: retry);
    if (request == null) return;
    emit(_loaded(category, busy: current.actionInProgress));
    try {
      final page = await _getPage(category: category, page: request.page);
      if (_pager.completeNext(request, page)) {
        emit(_loaded(category, busy: _busy()));
      }
    } on Failure catch (failure) {
      if (_pager.failNext(request, failure)) {
        emit(_loaded(category, busy: _busy()));
      }
    }
  }

  /// Pull to refresh or a realtime change: merge a fresh first page into the
  /// head and keep what is loaded below it. A failed merge is silent.
  Future<void> _onRefresh(
    InboxRefreshRequested event,
    Emitter<InboxState> emit,
  ) async {
    try {
      final current = state;
      if (current is InboxLoaded) {
        await _mergeHead(current.category, emit);
      } else if (current is InboxFailure) {
        await _loadFirst(current.category, emit);
      }
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _mergeHead(
    NotificationCategory category,
    Emitter<InboxState> emit,
  ) async {
    final head = _pager.beginHead();
    try {
      final page = await _getPage(category: category, page: 1);
      if (_pager.completeHead(head, page)) {
        _unread = page.unreadCount ?? _unread;
        emit(_loaded(category, busy: _busy()));
      }
    } on Failure {
      _pager.failHead(head);
    }
  }

  Future<void> _onOpened(
    InboxNotificationOpened event,
    Emitter<InboxState> emit,
  ) async {
    final current = state;
    if (current is! InboxLoaded) return;
    // A known link opens its page: the click is reported (best effort, never
    // delaying the navigation) and the page is asked to open. An absent or
    // unknown link only marks read, as before.
    final destination = NotificationLinks.tryResolve(event.notification.link);
    if (destination != null) {
      unawaited(
        _reportEngagement(
          event.notification.id,
          NotificationEngagement.clicked,
        ).then<void>((_) {}, onError: (Object _) {}),
      );
      final loaded = _loaded(current.category, busy: current.actionInProgress);
      emit(
        InboxNavigationRequested(
          loaded.category,
          items: loaded.items,
          unreadCount: loaded.unreadCount,
          hasMore: loaded.hasMore,
          loadingMore: loaded.loadingMore,
          loadMoreFailure: loaded.loadMoreFailure,
          actionInProgress: loaded.actionInProgress,
          destination: destination,
        ),
      );
      // Back to a plain state so the same tap later is a new transition.
      emit(loaded);
    }
    if (!event.notification.isUnread || current.actionInProgress) return;
    final id = event.notification.id;
    final seq = _loadSeq;
    final failure = await _runAction(() => _markRead(id), emit);
    final latest = state;
    if (failure != null || seq != _loadSeq || latest is! InboxLoaded) return;
    final now = DateTime.now();
    var wasUnread = false;
    _pager.patchWhere((item) => item.id == id, (item) {
      wasUnread = item.isUnread;
      return _read(item, now);
    });
    if (wasUnread) {
      final unread = latest.unreadCount;
      _unread = unread > 0 ? unread - 1 : 0;
    }
    emit(_loaded(latest.category));
  }

  Future<void> _onMarkAllRead(
    InboxMarkAllReadRequested event,
    Emitter<InboxState> emit,
  ) async {
    final current = state;
    if (current is! InboxLoaded || current.actionInProgress) return;
    final seq = _loadSeq;
    final failure = await _runAction(_markAllRead.call, emit);
    final latest = state;
    if (failure != null || seq != _loadSeq || latest is! InboxLoaded) return;
    final now = DateTime.now();
    _pager.patchWhere((item) => item.isUnread, (item) => _read(item, now));
    _unread = 0;
    final loaded = _loaded(latest.category);
    emit(
      InboxAllMarkedRead(
        loaded.category,
        items: loaded.items,
        unreadCount: loaded.unreadCount,
        hasMore: loaded.hasMore,
        loadingMore: loaded.loadingMore,
        loadMoreFailure: loaded.loadMoreFailure,
      ),
    );
  }

  /// Runs a mark-read [action] with the busy flag on. Returns the failure, or
  /// null when it succeeded (the busy flag stays on until the caller emits).
  Future<Failure?> _runAction(
    Future<void> Function() action,
    Emitter<InboxState> emit,
  ) async {
    final current = state as InboxLoaded;
    emit(_loaded(current.category, busy: true));
    try {
      await action();
    } on Failure catch (failure) {
      final latest = state;
      if (latest is InboxLoaded) {
        final loaded = _loaded(latest.category);
        emit(
          InboxActionFailed(
            loaded.category,
            items: loaded.items,
            unreadCount: loaded.unreadCount,
            hasMore: loaded.hasMore,
            loadingMore: loaded.loadingMore,
            loadMoreFailure: loaded.loadMoreFailure,
            failure: failure,
          ),
        );
      }
      return failure;
    }
    return null;
  }

  static AppNotification _read(AppNotification item, DateTime at) =>
      AppNotification(
        id: item.id,
        title: item.title,
        message: item.message,
        type: item.type,
        category: item.category,
        person: item.person,
        image: item.image,
        link: item.link,
        templateKey: item.templateKey,
        expiresAt: item.expiresAt,
        readAt: at,
        createdAt: item.createdAt,
      );

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
