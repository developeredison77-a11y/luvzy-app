import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/customer_api.dart';
import '../../../../core/utils/uuid.dart';
import '../../../discovery/presentation/state/discovery_providers.dart';
import '../../../safety/presentation/state/safety_providers.dart';
import '../../../session/session_controller.dart';
import '../../../wallet/presentation/state/wallet_providers.dart';
import '../../data/chat_models.dart';
import '../../data/chat_repository.dart';

const Object _keep = Object();

/// How often an open thread asks the server for new messages.
const chatPollInterval = Duration(seconds: 4);

final chatPollIntervalProvider = Provider<Duration>((ref) => chatPollInterval);

String _messageOf(Object error) => error is CustomerApiException
    ? error.message
    : 'Something went wrong. Please try again.';

// ---------------------------------------------------------------- list ----

@immutable
class ConversationsState {
  const ConversationsState({
    this.items = const [],
    this.search = '',
    this.currentPage = 0,
    this.lastPage = 1,
    this.loading = true,
    this.loadingMore = false,
    this.error,
  });
  final List<ChatConversation> items;
  final String search;
  final int currentPage;
  final int lastPage;
  final bool loading;
  final bool loadingMore;
  final String? error;
  bool get hasMore => currentPage < lastPage;
  bool get isEmpty => !loading && error == null && items.isEmpty;

  ConversationsState copyWith({
    List<ChatConversation>? items,
    String? search,
    int? currentPage,
    int? lastPage,
    bool? loading,
    bool? loadingMore,
    Object? error = _keep,
  }) => ConversationsState(
    items: items ?? this.items,
    search: search ?? this.search,
    currentPage: currentPage ?? this.currentPage,
    lastPage: lastPage ?? this.lastPage,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: identical(error, _keep) ? this.error : error as String?,
  );
}

final conversationsProvider =
    NotifierProvider.autoDispose<ConversationsController, ConversationsState>(
      ConversationsController.new,
    );

class ConversationsController extends AutoDisposeNotifier<ConversationsState> {
  int _generation = 0;

  @override
  ConversationsState build() {
    ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    unawaited(Future<void>.microtask(refresh));
    return const ConversationsState();
  }

  Future<void> refresh() => setSearch(state.search);

  Future<void> setSearch(String search) async {
    final generation = ++_generation;
    state = state.copyWith(search: search, loading: true, error: null);
    try {
      final page = await ref
          .read(chatRepositoryProvider)
          .conversations(search: search);
      if (generation != _generation) return;
      state = ConversationsState(
        items: page.items,
        search: search,
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        loading: false,
      );
    } on CustomerApiException catch (error) {
      if (generation != _generation) return;
      state = state.copyWith(loading: false, error: error.message);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final generation = _generation;
    state = state.copyWith(loadingMore: true, error: null);
    try {
      final page = await ref
          .read(chatRepositoryProvider)
          .conversations(search: state.search, page: state.currentPage + 1);
      if (generation != _generation) return;
      final known = {for (final item in state.items) item.id};
      state = state.copyWith(
        items: [
          ...state.items,
          ...page.items.where((item) => !known.contains(item.id)),
        ],
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        loadingMore: false,
      );
    } on CustomerApiException catch (error) {
      if (generation != _generation) return;
      state = state.copyWith(loadingMore: false, error: error.message);
    }
  }
}

// -------------------------------------------------------------- thread ----

enum SendOutcome { sent, rejected, failed, empty }

@immutable
class ThreadState {
  const ThreadState({
    this.conversation,
    this.messages = const [],
    this.hasOlder = false,
    this.nextBeforeId,
    this.loading = true,
    this.loadingOlder = false,
    this.sending = false,
    this.buying = false,
    this.unblocking = false,
    this.error,
    this.sendError,
    this.walletShortfall = false,
    this.version = 0,
  });
  final ChatConversation? conversation;

  /// Oldest first.
  final List<ChatMessageRecord> messages;
  final bool hasOlder;
  final int? nextBeforeId;
  final bool loading;
  final bool loadingOlder;
  final bool sending;
  final bool buying;

  /// A messages unblock is in flight.
  final bool unblocking;

  /// Why the thread could not be loaded.
  final String? error;

  /// The server's reason the last message was refused (for example the
  /// contact-details rule). Cleared when the member edits the draft.
  final String? sendError;

  /// The last extension purchase failed because the balance is too low.
  final bool walletShortfall;

  /// Bumped when messages are appended so the screen can scroll.
  final int version;

  int get lastId => messages.isEmpty ? 0 : messages.last.id;

  ThreadState copyWith({
    Object? conversation = _keep,
    List<ChatMessageRecord>? messages,
    bool? hasOlder,
    Object? nextBeforeId = _keep,
    bool? loading,
    bool? loadingOlder,
    bool? sending,
    bool? buying,
    bool? unblocking,
    Object? error = _keep,
    Object? sendError = _keep,
    bool? walletShortfall,
    int? version,
  }) => ThreadState(
    conversation: identical(conversation, _keep)
        ? this.conversation
        : conversation as ChatConversation?,
    messages: messages ?? this.messages,
    hasOlder: hasOlder ?? this.hasOlder,
    nextBeforeId: identical(nextBeforeId, _keep)
        ? this.nextBeforeId
        : nextBeforeId as int?,
    loading: loading ?? this.loading,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    sending: sending ?? this.sending,
    buying: buying ?? this.buying,
    unblocking: unblocking ?? this.unblocking,
    error: identical(error, _keep) ? this.error : error as String?,
    sendError: identical(sendError, _keep)
        ? this.sendError
        : sendError as String?,
    walletShortfall: walletShortfall ?? this.walletShortfall,
    version: version ?? this.version,
  );
}

final chatThreadProvider = NotifierProvider.autoDispose
    .family<ChatThreadController, ThreadState, int>(ChatThreadController.new);

class ChatThreadController extends AutoDisposeFamilyNotifier<ThreadState, int> {
  Timer? _timer;
  bool _active = false;
  bool _polling = false;
  bool _disposed = false;
  int _readSent = 0;

  // A retry of the same draft reuses its key so the server never stores the
  // message twice; a changed draft gets a new key.
  String? _sendKey;
  String? _sendBody;
  String? _extensionKey;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  @override
  ThreadState build(int arg) {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    unawaited(Future<void>.microtask(load));
    return const ThreadState();
  }

  Future<void> load() async {
    state = state.copyWith(loading: true, error: null);
    try {
      final results = await Future.wait([
        _repo.conversation(arg),
        _repo.messages(arg),
      ]);
      if (_disposed) return;
      final conversation = results[0] as ChatConversation;
      final page = results[1] as MessagesPage;
      state = state.copyWith(
        conversation: conversation,
        messages: page.items,
        hasOlder: page.hasMore,
        nextBeforeId: page.nextBeforeId,
        loading: false,
        version: state.version + 1,
      );
      unawaited(_markRead());
    } on CustomerApiException catch (error) {
      if (_disposed) return;
      state = state.copyWith(loading: false, error: error.message);
    }
  }

  /// Starts or pauses the 4 second poll. The screen calls this with true while
  /// it is visible and the app is in the foreground.
  void setActive(bool active) {
    if (_active == active) return;
    _active = active;
    _timer?.cancel();
    _timer = null;
    if (active) {
      _timer = Timer.periodic(
        ref.read(chatPollIntervalProvider),
        (_) => unawaited(poll()),
      );
      // Catch up immediately after returning to the foreground.
      if (!state.loading && state.error == null) unawaited(poll());
    }
  }

  Future<void> poll() async {
    if (_polling || _disposed || state.loading || state.conversation == null) {
      return;
    }
    _polling = true;
    try {
      final results = await Future.wait([
        _repo.messages(arg, afterId: state.lastId),
        _repo.conversation(arg),
      ]);
      if (_disposed) return;
      final page = results[0] as MessagesPage;
      final conversation = results[1] as ChatConversation;
      final fresh = _newOnly(page.items);
      state = state.copyWith(
        conversation: conversation,
        messages: fresh.isEmpty ? null : [...state.messages, ...fresh],
        version: fresh.isEmpty ? null : state.version + 1,
      );
      if (fresh.any((message) => !message.mine)) unawaited(_markRead());
    } on CustomerApiException {
      // Polling is best effort; the next tick retries.
    } finally {
      _polling = false;
    }
  }

  List<ChatMessageRecord> _newOnly(List<ChatMessageRecord> incoming) {
    final known = {for (final message in state.messages) message.id};
    return incoming.where((message) => !known.contains(message.id)).toList();
  }

  Future<void> _markRead() async {
    final newest = state.messages.lastWhere(
      (message) => !message.mine,
      orElse: () => ChatMessageRecord(
        id: 0,
        senderId: 0,
        body: '',
        mine: true,
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      ),
    );
    if (newest.id == 0 || newest.id <= _readSent) return;
    _readSent = newest.id;
    try {
      await _repo.markRead(arg, throughId: newest.id);
    } on CustomerApiException {
      _readSent = 0;
    }
  }

  Future<void> loadOlder() async {
    final before = state.nextBeforeId;
    if (state.loadingOlder || !state.hasOlder || before == null) return;
    state = state.copyWith(loadingOlder: true);
    try {
      final page = await _repo.messages(arg, beforeId: before);
      if (_disposed) return;
      final known = {for (final message in state.messages) message.id};
      state = state.copyWith(
        messages: [
          ...page.items.where((message) => !known.contains(message.id)),
          ...state.messages,
        ],
        hasOlder: page.hasMore,
        nextBeforeId: page.nextBeforeId,
        loadingOlder: false,
      );
    } on CustomerApiException catch (error) {
      if (_disposed) return;
      state = state.copyWith(loadingOlder: false, sendError: error.message);
    }
  }

  void clearSendError() {
    if (state.sendError != null) state = state.copyWith(sendError: null);
  }

  Future<SendOutcome> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return SendOutcome.empty;
    if (state.sending) return SendOutcome.failed;
    if (_sendBody != body) {
      _sendBody = body;
      _sendKey = uuidV4();
    }
    state = state.copyWith(sending: true, sendError: null);
    try {
      final message = await _repo.send(
        arg,
        body: body,
        idempotencyKey: _sendKey!,
      );
      _sendKey = null;
      _sendBody = null;
      if (_disposed) return SendOutcome.sent;
      final fresh = _newOnly([message]);
      state = state.copyWith(
        messages: [...state.messages, ...fresh],
        sending: false,
        version: state.version + 1,
      );
      unawaited(_refreshConversation());
      // A boy's message may have paid for a package from his coins: reload
      // the balance so the header and the chat banner stay correct.
      if (state.conversation?.messaging.unlimited == false) {
        unawaited(ref.read(walletProvider.notifier).refresh());
      }
      return SendOutcome.sent;
    } on CustomerApiException catch (error) {
      if (_disposed) return SendOutcome.failed;
      // A definitive answer from the server (validation, limit, forbidden)
      // means the draft will not be accepted as is; transport errors keep the
      // key so a retry cannot duplicate the message.
      final definitive = error.fromApi;
      if (definitive) {
        _sendKey = null;
        _sendBody = null;
      }
      state = state.copyWith(sending: false, sendError: error.message);
      if (error.isConflict || error.statusCode == 403) {
        unawaited(_refreshConversation());
      }
      return error.statusCode == 422
          ? SendOutcome.rejected
          : SendOutcome.failed;
    }
  }

  Future<void> _refreshConversation() async {
    try {
      final conversation = await _repo.conversation(arg);
      if (_disposed) return;
      state = state.copyWith(conversation: conversation);
    } on CustomerApiException {
      // Keep what we have.
    }
  }

  /// Buys the next message package. Returns true when it succeeded.
  Future<bool> buyExtension() async {
    if (state.buying) return false;
    _extensionKey ??= uuidV4();
    state = state.copyWith(
      buying: true,
      sendError: null,
      walletShortfall: false,
    );
    try {
      final conversation = await _repo.purchaseExtension(
        arg,
        idempotencyKey: _extensionKey!,
      );
      _extensionKey = null;
      if (_disposed) return true;
      state = state.copyWith(conversation: conversation, buying: false);
      unawaited(ref.read(walletProvider.notifier).refresh());
      return true;
    } on CustomerApiException catch (error) {
      if (_disposed) return false;
      if (error.fromApi) _extensionKey = null;
      state = state.copyWith(
        buying: false,
        sendError: error.message,
        walletShortfall:
            error.statusCode == 422 && error.fieldErrors.containsKey('coins'),
      );
      unawaited(_refreshConversation());
      return false;
    }
  }

  /// Blocks the other member: [scope] `chat` stops messages only, `all`
  /// blocks them on LUVZY (the conversation is then gone for both).
  Future<ChatBlockOutcome> block(String scope) async {
    try {
      final result = await _repo.block(arg, scope);
      return _applyBlockResult(result);
    } catch (error) {
      return (
        blockedEverywhere: false,
        error: _messageOrFallback(
          error,
          'This member could not be blocked. Try again.',
        ),
      );
    }
  }

  /// Removes the viewer's messages block.
  Future<ChatBlockOutcome> unblockMessages() async {
    if (state.unblocking) return (blockedEverywhere: false, error: null);
    state = state.copyWith(unblocking: true, sendError: null);
    try {
      final result = await _repo.unblock(arg);
      if (!_disposed) state = state.copyWith(unblocking: false);
      return _applyBlockResult(result);
    } catch (error) {
      final message = _messageOrFallback(
        error,
        'Messages could not be unblocked. Try again.',
      );
      if (!_disposed) {
        state = state.copyWith(unblocking: false, sendError: message);
      }
      return (blockedEverywhere: false, error: message);
    }
  }

  Future<ChatBlockOutcome> _applyBlockResult(ChatBlockResult result) async {
    final blocked = blockedMembersProvider;
    if (ref.exists(blocked)) ref.invalidate(blocked);
    final list = conversationsProvider;
    if (ref.exists(list)) ref.invalidate(list);
    if (result.blockedEverywhere) {
      // Hidden from discovery both ways now.
      for (final scope in ExploreScope.values) {
        final explore = exploreControllerProvider(scope);
        if (ref.exists(explore)) ref.invalidate(explore);
      }
      if (ref.exists(activeProfilesProvider)) {
        ref.invalidate(activeProfilesProvider);
      }
      setActive(false);
      return (blockedEverywhere: true, error: null);
    }
    final conversation = result.conversation;
    if (_disposed) return (blockedEverywhere: false, error: null);
    if (conversation != null) {
      state = state.copyWith(conversation: conversation, sendError: null);
    } else {
      await _refreshConversation();
    }
    return (blockedEverywhere: false, error: null);
  }

  String _messageOrFallback(Object error, String fallback) =>
      error is CustomerApiException && error.message.isNotEmpty
      ? (error.statusCode == 429
            ? 'Too many attempts. Please wait a moment and try again.'
            : error.message)
      : fallback;
}

/// The result of blocking or unblocking from a conversation.
typedef ChatBlockOutcome = ({bool blockedEverywhere, String? error});

/// Opens (or creates) the conversation with [participantId]. Returns the
/// conversation id, or throws [CustomerApiException] with the server message.
final openConversationProvider = Provider<Future<int> Function(int)>((ref) {
  return (participantId) async {
    final conversation = await ref
        .read(chatRepositoryProvider)
        .open(participantId);
    return conversation.id;
  };
});

String chatErrorMessage(Object error) => _messageOf(error);
