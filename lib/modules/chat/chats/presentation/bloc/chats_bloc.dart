import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../domain/entities/chat_activity.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../../../domain/usecases/get_conversations.dart';
import '../../../domain/usecases/watch_chat_activity.dart';
import '../../../domain/usecases/watch_chat_changes.dart';
import 'chats_event.dart';
import 'chats_state.dart';

/// The member's conversations: search, unread filter, paging, live
/// refresh. Website: Chats page (list side). Pages load as the reader
/// scrolls; a [Paginator] keeps the rows and the stale-response guard.
/// A conversation that gets a message jumps to the top, so a live refresh
/// merges a fresh page one with the union rule.
class ChatsBloc extends Bloc<ChatsEvent, ChatsState> {
  ChatsBloc({
    required GetConversations getConversations,
    required WatchChatChanges watchChanges,
    required WatchChatActivity watchActivity,
  }) : _getConversations = getConversations,
       _watchChanges = watchChanges,
       _watchActivity = watchActivity,
       super(const ChatsInitial()) {
    on<ChatsStarted>(_onStarted);
    on<ChatsRetried>(_onRetried);
    on<ChatsRefreshRequested>(_onRefresh);
    on<ChatsChangesArrived>(_onChangesArrived);
    on<ChatsConversationRead>(_onConversationRead);
    on<ChatsSearchChanged>(_onSearch);
    on<ChatsLoadMoreRequested>((event, emit) => _loadNext(emit));
    on<ChatsLoadMoreRetried>((event, emit) => _loadNext(emit, retry: true));
    on<ChatsFilterChanged>(_onFilter);
  }

  final GetConversations _getConversations;
  final WatchChatChanges _watchChanges;
  final WatchChatActivity _watchActivity;
  StreamSubscription<void>? _changes;
  StreamSubscription<ChatActivity>? _activity;

  final _pager = Paginator<ChatConversation, int>(
    keyOf: (conversation) => conversation.id,
    perPage: conversationsPageSize,
    headMerge: HeadMerge.union,
  );

  /// Bumped by every first-page load; older answers are dropped.
  int _loadSeq = 0;
  String _search = '';
  bool _unreadOnly = false;

  Future<void> _onStarted(ChatsStarted event, Emitter<ChatsState> emit) async {
    await _changes?.cancel();
    await _activity?.cancel();
    _changes = _watchChanges().listen((_) => add(const ChatsChangesArrived()));
    _activity = _watchActivity().listen((activity) {
      if (activity is! ChatMessagesRead) return;
      final id = activity.conversationId;
      add(id == null ? const ChatsChangesArrived() : ChatsConversationRead(id));
    });
    await _loadFirst(emit, search: _search, showLoading: true);
  }

  Future<void> _onRetried(ChatsRetried event, Emitter<ChatsState> emit) =>
      _loadFirst(emit, search: _search, showLoading: true);

  Future<void> _onSearch(
    ChatsSearchChanged event,
    Emitter<ChatsState> emit,
  ) async {
    final query = event.query.trim();
    if (query == _search && state is! ChatsInitial) return;
    _search = query;
    await _loadFirst(emit, search: query, showLoading: true);
  }

  Future<void> _onFilter(
    ChatsFilterChanged event,
    Emitter<ChatsState> emit,
  ) async {
    final current = state;
    if (current is! ChatsLoaded || current.unreadOnly == event.unreadOnly) {
      return;
    }
    _unreadOnly = event.unreadOnly;
    emit(_loaded());
  }

  Future<void> _onRefresh(
    ChatsRefreshRequested event,
    Emitter<ChatsState> emit,
  ) async {
    try {
      final current = state;
      if (current is ChatsInitial) return;
      await _loadFirst(
        emit,
        search: _search,
        showLoading: current is! ChatsLoaded,
      );
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  ChatsLoaded _loaded() {
    final failure = _pager.failure;
    return ChatsLoaded(
      items: _pager.items,
      search: _search,
      total: _pager.total ?? _pager.length,
      hasMore: _pager.hasMore,
      unreadOnly: _unreadOnly,
      loadingMore: _pager.loadingMore,
      loadMoreFailure: failure is Failure ? failure : null,
    );
  }

  /// Restarts at page one for [search]. A background reload keeps the list on
  /// screen and swaps it when the answer arrives; a failed one keeps it.
  Future<void> _loadFirst(
    Emitter<ChatsState> emit, {
    required String search,
    required bool showLoading,
  }) async {
    final seq = ++_loadSeq;
    if (showLoading) {
      _pager.reset();
      emit(ChatsLoading(search: search));
    }
    try {
      final page = await _getConversations(
        search: search,
        perPage: conversationsPageSize,
      );
      if (seq != _loadSeq) return;
      _pager.applyFirst(_pager.reset(), page);
      emit(_loaded());
    } on Failure catch (failure) {
      if (seq != _loadSeq) return;
      if (state is! ChatsLoaded) emit(ChatsFailure(failure, search: search));
    }
  }

  /// Loads the next page. Ignored while one is in flight, at the end of the
  /// list, and while a failure waits for its retry.
  Future<void> _loadNext(Emitter<ChatsState> emit, {bool retry = false}) async {
    if (state is! ChatsLoaded) return;
    final request = _pager.beginNext(retry: retry);
    if (request == null) return;
    emit(_loaded());
    try {
      final page = await _getConversations(
        search: _search,
        page: request.page,
        perPage: conversationsPageSize,
      );
      if (_pager.completeNext(request, page)) emit(_loaded());
    } on Failure catch (failure) {
      if (_pager.failNext(request, failure)) emit(_loaded());
    }
  }

  /// Realtime: merge a fresh page one into the head and keep what is loaded
  /// below it. A failed merge is silent. Without a list on screen it loads
  /// the first page.
  Future<void> _onChangesArrived(
    ChatsChangesArrived event,
    Emitter<ChatsState> emit,
  ) async {
    final current = state;
    if (current is ChatsInitial) return;
    if (current is! ChatsLoaded) {
      await _loadFirst(emit, search: _search, showLoading: true);
      return;
    }
    final head = _pager.beginHead();
    try {
      final page = await _getConversations(
        search: _search,
        perPage: conversationsPageSize,
      );
      if (_pager.completeHead(head, page)) emit(_loaded());
    } on Failure {
      _pager.failHead(head);
    }
  }

  /// A thread marked [event.conversationId] read. Reading does not reorder
  /// the list, so the row is patched where it is; no request is needed.
  void _onConversationRead(
    ChatsConversationRead event,
    Emitter<ChatsState> emit,
  ) {
    if (state is! ChatsLoaded) return;
    final changed = _pager.patchWhere(
      (c) => c.id == event.conversationId && c.unreadCount > 0,
      (c) => ChatConversation(
        id: c.id,
        participant: c.participant,
        messaging: c.messaging,
        latestMessage: c.latestMessage,
        unreadCount: 0,
        updatedAt: c.updatedAt,
        readThroughId: c.readThroughId,
        deliveredThroughId: c.deliveredThroughId,
      ),
    );
    if (changed > 0) emit(_loaded());
    // A head request that started before the read was committed would bring
    // the badge back. Start a newer one so the older answer is dropped.
    if (_pager.refreshing) add(const ChatsChangesArrived());
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _activity?.cancel();
    return super.close();
  }
}
