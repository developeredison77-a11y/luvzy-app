import 'dart:async';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/chat_activity.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../../../domain/usecases/get_conversations.dart';
import '../../../domain/usecases/watch_chat_activity.dart';
import '../../../domain/usecases/watch_chat_changes.dart';
import 'chats_event.dart';
import 'chats_state.dart';

/// The member's conversations: search, unread filter, paging, live
/// refresh. Website: Chats page (list side).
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
    on<ChatsSearchChanged>(_onSearch);
    on<ChatsLoadMoreRequested>(_onLoadMore);
    on<ChatsFilterChanged>(_onFilter);
  }

  /// Pages a live refresh reloads at most, so a long list stays current
  /// without a request per page.
  static const _maxRefreshPages = 5;

  final GetConversations _getConversations;
  final WatchChatChanges _watchChanges;
  final WatchChatActivity _watchActivity;
  StreamSubscription<void>? _changes;
  StreamSubscription<ChatActivity>? _activity;

  /// Bumped by every first-page load; older answers are dropped.
  int _generation = 0;
  String _search = '';

  Future<void> _onStarted(ChatsStarted event, Emitter<ChatsState> emit) async {
    await _changes?.cancel();
    await _activity?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const ChatsRefreshRequested()),
    );
    _activity = _watchActivity().listen((activity) {
      if (activity is ChatMessagesRead) add(const ChatsRefreshRequested());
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
    emit(
      ChatsLoaded(
        items: current.items,
        search: current.search,
        currentPage: current.currentPage,
        lastPage: current.lastPage,
        total: current.total,
        unreadOnly: event.unreadOnly,
        loadingMore: current.loadingMore,
        loadMoreFailure: current.loadMoreFailure,
      ),
    );
  }

  Future<void> _onRefresh(
    ChatsRefreshRequested event,
    Emitter<ChatsState> emit,
  ) async {
    try {
      final current = state;
      if (current is ChatsInitial) return;
      final pages = current is ChatsLoaded
          ? min(max(current.currentPage, 1), _maxRefreshPages)
          : 1;
      await _loadFirst(
        emit,
        search: _search,
        showLoading: current is! ChatsLoaded,
        pages: pages,
      );
    } finally {
      event.done?.complete();
    }
  }

  /// Loads pages 1..[pages] for [search] and shows them. A failed
  /// background reload keeps the list on screen.
  Future<void> _loadFirst(
    Emitter<ChatsState> emit, {
    required String search,
    required bool showLoading,
    int pages = 1,
  }) async {
    final generation = ++_generation;
    final unreadOnly = switch (state) {
      ChatsLoaded(:final unreadOnly) => unreadOnly,
      _ => false,
    };
    if (showLoading) emit(ChatsLoading(search: search));
    try {
      final items = <ChatConversation>[];
      var currentPage = 1;
      var lastPage = 1;
      var total = 0;
      for (var page = 1; page <= pages; page++) {
        final result = await _getConversations(
          search: search,
          page: page,
          perPage: conversationsPageSize,
        );
        if (generation != _generation) return;
        final known = {for (final item in items) item.id};
        items.addAll(result.items.where((item) => !known.contains(item.id)));
        currentPage = result.currentPage;
        lastPage = result.lastPage;
        total = result.total;
        if (!result.hasMore) break;
      }
      emit(
        ChatsLoaded(
          items: items,
          search: search,
          currentPage: currentPage,
          lastPage: lastPage,
          total: total,
          unreadOnly: unreadOnly,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      if (state is! ChatsLoaded) emit(ChatsFailure(failure, search: search));
    }
  }

  Future<void> _onLoadMore(
    ChatsLoadMoreRequested event,
    Emitter<ChatsState> emit,
  ) async {
    final start = state;
    if (start is! ChatsLoaded || start.loadingMore || !start.hasMore) return;
    final generation = _generation;
    emit(
      ChatsLoaded(
        items: start.items,
        search: start.search,
        currentPage: start.currentPage,
        lastPage: start.lastPage,
        total: start.total,
        unreadOnly: start.unreadOnly,
        loadingMore: true,
      ),
    );
    try {
      final page = await _getConversations(
        search: start.search,
        page: start.currentPage + 1,
        perPage: conversationsPageSize,
      );
      final current = state;
      if (generation != _generation || current is! ChatsLoaded) return;
      final known = {for (final item in current.items) item.id};
      emit(
        ChatsLoaded(
          items: [
            ...current.items,
            ...page.items.where((item) => !known.contains(item.id)),
          ],
          search: current.search,
          currentPage: page.currentPage,
          lastPage: page.lastPage,
          total: page.total,
          unreadOnly: current.unreadOnly,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (generation != _generation || current is! ChatsLoaded) return;
      emit(
        ChatsLoaded(
          items: current.items,
          search: current.search,
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          total: current.total,
          unreadOnly: current.unreadOnly,
          loadMoreFailure: failure,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _activity?.cancel();
    return super.close();
  }
}
