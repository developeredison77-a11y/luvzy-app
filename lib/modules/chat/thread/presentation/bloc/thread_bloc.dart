import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/utils/uuid.dart';
import '../../../domain/entities/chat_activity.dart';
import '../../../domain/entities/chat_block.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../../../domain/entities/chat_pages.dart';
import '../../../domain/usecases/block_chat.dart';
import '../../../domain/usecases/get_conversation.dart';
import '../../../domain/usecases/get_messages.dart';
import '../../../domain/usecases/mark_conversation_read.dart';
import '../../../domain/usecases/open_conversation.dart';
import '../../../domain/usecases/purchase_chat_extension.dart';
import '../../../domain/usecases/report_chat_activity.dart';
import '../../../domain/usecases/send_message.dart';
import '../../../domain/usecases/unblock_chat.dart';
import '../../../domain/usecases/watch_chat_changes.dart';
import 'thread_event.dart';
import 'thread_state.dart';

/// How often an open thread asks the server for new messages. Live updates
/// arrive through the socket; this is the fallback when it is down.
const chatPollInterval = Duration(seconds: 4);

/// How often it asks while the socket is live: a safety net, since every hint
/// and every return to the front refreshes at once.
const chatSafetyPollInterval = Duration(seconds: 30);

/// One conversation: messages, sending, paid extensions, blocks. Website:
/// Chats page (thread side).
class ThreadBloc extends Bloc<ThreadEvent, ThreadState> {
  ThreadBloc({
    required GetConversation getConversation,
    required OpenConversation openConversation,
    required GetMessages getMessages,
    required SendMessage sendMessage,
    required MarkConversationRead markRead,
    required PurchaseChatExtension purchaseExtension,
    required BlockChat blockChat,
    required UnblockChat unblockChat,
    required WatchChatChanges watchChanges,
    required ReportChatActivity reportActivity,
    this.pollInterval = chatPollInterval,
    this.safetyPollInterval = chatSafetyPollInterval,
    String Function() newKey = uuidV4,
  }) : _getConversation = getConversation,
       _openConversation = openConversation,
       _getMessages = getMessages,
       _sendMessage = sendMessage,
       _markRead = markRead,
       _purchaseExtension = purchaseExtension,
       _blockChat = blockChat,
       _unblockChat = unblockChat,
       _watchChanges = watchChanges,
       _reportActivity = reportActivity,
       _newKey = newKey,
       super(const ThreadInitial()) {
    on<ThreadStarted>(_onStarted);
    on<ThreadRetried>(_onRetried);
    on<ThreadForegroundChanged>(_onForeground);
    on<ThreadRefreshRequested>(_onRefresh);
    on<ThreadOlderRequested>(_onOlder);
    on<ThreadSendRequested>(_onSend);
    on<ThreadDraftChanged>(_onDraftChanged);
    on<ThreadExtensionRequested>(_onExtension);
    on<ThreadBlockRequested>(_onBlock);
    on<ThreadUnblockRequested>(_onUnblock);
  }

  final Duration pollInterval;
  final Duration safetyPollInterval;
  final GetConversation _getConversation;
  final OpenConversation _openConversation;
  final GetMessages _getMessages;
  final SendMessage _sendMessage;
  final MarkConversationRead _markRead;
  final PurchaseChatExtension _purchaseExtension;
  final BlockChat _blockChat;
  final UnblockChat _unblockChat;
  final WatchChatChanges _watchChanges;
  final ReportChatActivity _reportActivity;
  final String Function() _newKey;

  StreamSubscription<void>? _changes;
  Timer? _timer;
  ThreadStarted? _start;
  int? _conversationId;
  bool _foreground = false;
  bool _refreshing = false;
  bool _refreshAgain = false;

  // Timer ticks skipped since the last refresh (socket live).
  int _quietTicks = 0;

  int get _safetyTicks => pollInterval > Duration.zero
      ? (safetyPollInterval.inMicroseconds / pollInterval.inMicroseconds).ceil()
      : 1;

  /// Highest incoming message id already reported read.
  int _readSent = 0;

  // A retry of the same draft reuses its key so the server never stores the
  // message twice; a changed draft gets a new key.
  String? _sendKey;
  String? _sendBody;
  String? _extensionKey;

  Future<void> _onStarted(
    ThreadStarted event,
    Emitter<ThreadState> emit,
  ) async {
    _start = event;
    await _changes?.cancel();
    _changes = _watchChanges(
      withWallet: true,
    ).listen((_) => add(const ThreadRefreshRequested()));
    await _load(emit);
  }

  Future<void> _onRetried(ThreadRetried event, Emitter<ThreadState> emit) =>
      _load(emit);

  Future<void> _load(Emitter<ThreadState> emit) async {
    final start = _start;
    if (start == null) return;
    emit(const ThreadLoading());
    try {
      var id = _conversationId ?? start.conversationId;
      if (id == null) {
        final participantId = start.participantId;
        if (participantId == null) {
          emit(const ThreadFailure(Failure(FailureKind.notFound)));
          return;
        }
        id = (await _openConversation(participantId)).id;
      }
      _conversationId = id;
      final results = await Future.wait<Object>([
        _getConversation(id),
        _getMessages(id, limit: threadPageSize),
      ]);
      final conversation = results[0] as ChatConversation;
      final page = results[1] as MessagesPage;
      final ready = ThreadReady(
        conversation: conversation,
        messages: page.items,
        olderBeforeId: page.hasMore ? page.nextBeforeId : null,
        tick: 1,
      );
      emit(ready);
      unawaited(_markIncomingRead(ready));
    } on Failure catch (failure) {
      emit(ThreadFailure(failure));
    }
  }

  void _onForeground(ThreadForegroundChanged event, Emitter<ThreadState> emit) {
    if (_foreground == event.foreground) return;
    _foreground = event.foreground;
    _timer?.cancel();
    _timer = null;
    if (!_foreground) return;
    _quietTicks = 0;
    _timer = Timer.periodic(pollInterval, (_) {
      if (isClosed) return;
      // Socket live: hints refresh at once, so only a slow safety poll.
      if (_watchChanges.isLive && ++_quietTicks < _safetyTicks) return;
      add(const ThreadRefreshRequested());
    });
    final current = state;
    if (current is ThreadReady) {
      // Catch up at once after coming back to the front.
      add(const ThreadRefreshRequested());
      unawaited(_markIncomingRead(current));
    }
  }

  /// New messages and the conversation's allowance and blocks, one at a
  /// time (a request arriving meanwhile runs once more afterwards).
  Future<void> _onRefresh(
    ThreadRefreshRequested event,
    Emitter<ThreadState> emit,
  ) async {
    final id = _conversationId;
    if (id == null || state is! ThreadReady) return;
    _quietTicks = 0;
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshAgain = false;
        final current = state;
        if (current is! ThreadReady) return;
        final results = await Future.wait<Object>([
          _getConversation(id),
          _getMessages(id, afterId: current.lastId, limit: 100),
        ]);
        final latest = state;
        if (isClosed || latest is! ThreadReady) return;
        final conversation = results[0] as ChatConversation;
        final page = results[1] as MessagesPage;
        final known = {for (final message in latest.messages) message.id};
        final fresh = [
          for (final message in page.items)
            if (!known.contains(message.id)) message,
        ];
        final next = ThreadReady(
          conversation: conversation,
          messages: fresh.isEmpty
              ? latest.messages
              : [...latest.messages, ...fresh],
          olderBeforeId: latest.olderBeforeId,
          loadingOlder: latest.loadingOlder,
          olderFailure: latest.olderFailure,
          busy: latest.busy,
          failure: latest.failure,
          shortfall: latest.shortfall,
          tick: fresh.isEmpty ? latest.tick : latest.tick + 1,
        );
        emit(next);
        if (fresh.any((message) => !message.mine)) {
          unawaited(_markIncomingRead(next));
        }
      } while (_refreshAgain && !isClosed);
    } on Failure {
      // Refreshing is best effort; the next tick or change retries.
    } finally {
      _refreshing = false;
    }
  }

  /// Marks the newest incoming message read, only while the thread is in
  /// front of the member.
  Future<void> _markIncomingRead(ThreadReady from) async {
    if (!_foreground) return;
    final id = _conversationId;
    if (id == null) return;
    var newest = 0;
    for (final message in from.messages) {
      if (!message.mine && message.id > newest) newest = message.id;
    }
    if (newest == 0 || newest <= _readSent) return;
    _readSent = newest;
    try {
      final count = await _markRead(id, throughId: newest);
      if (!isClosed) {
        _reportActivity(ChatMessagesRead(count, conversationId: id));
      }
    } on Failure {
      _readSent = 0;
    }
  }

  Future<void> _onOlder(
    ThreadOlderRequested event,
    Emitter<ThreadState> emit,
  ) async {
    final id = _conversationId;
    final start = state;
    if (id == null || start is! ThreadReady) return;
    final before = start.olderBeforeId;
    if (start.loadingOlder || before == null) return;
    emit(
      ThreadReady(
        conversation: start.conversation,
        messages: start.messages,
        olderBeforeId: start.olderBeforeId,
        loadingOlder: true,
        busy: start.busy,
        failure: start.failure,
        shortfall: start.shortfall,
        tick: start.tick,
      ),
    );
    try {
      final page = await _getMessages(
        id,
        beforeId: before,
        limit: threadPageSize,
      );
      final current = state;
      if (current is! ThreadReady) return;
      final known = {for (final message in current.messages) message.id};
      emit(
        ThreadReady(
          conversation: current.conversation,
          messages: [
            ...page.items.where((message) => !known.contains(message.id)),
            ...current.messages,
          ],
          olderBeforeId: page.hasMore ? page.nextBeforeId : null,
          busy: current.busy,
          failure: current.failure,
          shortfall: current.shortfall,
          tick: current.tick,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! ThreadReady) return;
      // Pauses automatic loading; the thread shows Try again at the top.
      emit(
        ThreadReady(
          conversation: current.conversation,
          messages: current.messages,
          olderBeforeId: current.olderBeforeId,
          olderFailure: failure,
          busy: current.busy,
          failure: current.failure,
          shortfall: current.shortfall,
          tick: current.tick,
        ),
      );
    }
  }

  void _onDraftChanged(ThreadDraftChanged event, Emitter<ThreadState> emit) {
    final current = state;
    if (current is! ThreadReady || current.failure == null) return;
    emit(
      ThreadReady(
        conversation: current.conversation,
        messages: current.messages,
        olderBeforeId: current.olderBeforeId,
        loadingOlder: current.loadingOlder,
        olderFailure: current.olderFailure,
        busy: current.busy,
        shortfall: current.shortfall,
        tick: current.tick,
      ),
    );
  }

  Future<void> _onSend(
    ThreadSendRequested event,
    Emitter<ThreadState> emit,
  ) async {
    final id = _conversationId;
    final start = state;
    final body = event.text.trim();
    if (id == null ||
        start is! ThreadReady ||
        body.isEmpty ||
        start.busy != ThreadBusy.idle ||
        !start.conversation.messaging.canSend ||
        start.conversation.messaging.locked ||
        start.conversation.messaging.startBlocked) {
      return;
    }
    if (_sendBody != body) {
      _sendBody = body;
      _sendKey = _newKey();
    }
    emit(_withBusy(start, ThreadBusy.sending));
    try {
      final message = await _sendMessage(
        id,
        body: body,
        idempotencyKey: _sendKey!,
        expectedPackageCoins: start.conversation.messaging.package?.coins,
      );
      _sendKey = null;
      _sendBody = null;
      final current = state;
      if (current is! ThreadReady) return;
      final known = {for (final item in current.messages) item.id};
      final sent = ThreadReady(
        conversation: current.conversation,
        messages: known.contains(message.id)
            ? current.messages
            : [...current.messages, message],
        olderBeforeId: current.olderBeforeId,
        loadingOlder: current.loadingOlder,
        olderFailure: current.olderFailure,
        tick: current.tick + 1,
      );
      emit(ThreadMessageSent(sent));
      await _reloadConversation(emit);
      // A member's message may have paid for a package from his coins: let
      // the wallet and header reload their balance.
      if (!isClosed && sent.conversation.messaging.isMetered) {
        _reportActivity(const ChatCoinsSpent());
      }
    } on Failure catch (failure) {
      // An answer from the server (validation, limit, forbidden) means the
      // draft will not be accepted as it is; a lost connection or a server
      // fault keeps the key so a retry cannot store the message twice.
      if (_isDefinitive(failure)) {
        _sendKey = null;
        _sendBody = null;
      }
      final current = state;
      if (current is! ThreadReady) return;
      emit(
        ThreadReady(
          conversation: current.conversation,
          messages: current.messages,
          olderBeforeId: current.olderBeforeId,
          loadingOlder: current.loadingOlder,
          olderFailure: current.olderFailure,
          failure: failure,
          tick: current.tick,
        ),
      );
      // 409: the allowance changed. 403: the chat was blocked meanwhile, so
      // the composer gives way to the blocked bar.
      if (failure.kind == FailureKind.conflict ||
          failure.kind == FailureKind.forbidden) {
        await _reloadConversation(emit);
      }
    }
  }

  Future<void> _onExtension(
    ThreadExtensionRequested event,
    Emitter<ThreadState> emit,
  ) async {
    final id = _conversationId;
    final start = state;
    if (id == null || start is! ThreadReady || start.busy != ThreadBusy.idle) {
      return;
    }
    final offer = start.conversation.messaging.extension;
    if (offer == null) return;
    _extensionKey ??= _newKey();
    emit(
      ThreadReady(
        conversation: start.conversation,
        messages: start.messages,
        olderBeforeId: start.olderBeforeId,
        loadingOlder: start.loadingOlder,
        olderFailure: start.olderFailure,
        busy: ThreadBusy.buying,
        tick: start.tick,
      ),
    );
    try {
      final conversation = await _purchaseExtension(
        id,
        idempotencyKey: _extensionKey!,
        expectedCoins: offer.coins,
      );
      _extensionKey = null;
      final current = state;
      if (current is! ThreadReady) return;
      emit(
        ThreadExtensionBought(
          ThreadReady(
            conversation: conversation,
            messages: current.messages,
            olderBeforeId: current.olderBeforeId,
            loadingOlder: current.loadingOlder,
            olderFailure: current.olderFailure,
            tick: current.tick,
          ),
          messagesAdded: offer.messages,
        ),
      );
      _reportActivity(const ChatCoinsSpent());
    } on Failure catch (failure) {
      if (_isDefinitive(failure)) _extensionKey = null;
      final current = state;
      if (current is! ThreadReady) return;
      emit(
        ThreadReady(
          conversation: current.conversation,
          messages: current.messages,
          olderBeforeId: current.olderBeforeId,
          loadingOlder: current.loadingOlder,
          olderFailure: current.olderFailure,
          failure: failure,
          shortfall: _isShortfall(failure),
          tick: current.tick,
        ),
      );
      // The price or allowance may have changed: show what is true now.
      await _reloadConversation(emit);
    }
  }

  Future<void> _onBlock(
    ThreadBlockRequested event,
    Emitter<ThreadState> emit,
  ) async {
    final id = _conversationId;
    final start = state;
    if (id == null || start is! ThreadReady || start.busy != ThreadBusy.idle) {
      return;
    }
    emit(_withBusy(start, ThreadBusy.blocking));
    try {
      final result = await _blockChat(id, event.scope);
      final updated = await _afterBlockChange(
        result.conversation,
        result.blockedEverywhere || event.scope == ChatBlockScope.everywhere,
        emit,
      );
      if (updated == null) return;
      emit(ThreadMessagesBlocked(updated));
    } on Failure catch (failure) {
      _emitActionFailed(emit, ThreadAction.block, failure);
    }
  }

  Future<void> _onUnblock(
    ThreadUnblockRequested event,
    Emitter<ThreadState> emit,
  ) async {
    final id = _conversationId;
    final start = state;
    if (id == null || start is! ThreadReady || start.busy != ThreadBusy.idle) {
      return;
    }
    emit(
      ThreadReady(
        conversation: start.conversation,
        messages: start.messages,
        olderBeforeId: start.olderBeforeId,
        loadingOlder: start.loadingOlder,
        olderFailure: start.olderFailure,
        busy: ThreadBusy.unblocking,
        tick: start.tick,
      ),
    );
    try {
      final result = await _unblockChat(id);
      final updated = await _afterBlockChange(
        result.conversation,
        result.blockedEverywhere,
        emit,
      );
      if (updated == null) return;
      emit(ThreadMessagesUnblocked(updated));
    } on Failure catch (failure) {
      _emitActionFailed(emit, ThreadAction.unblock, failure);
    }
  }

  /// The thread after a block change, or null when the members are blocked
  /// on LUVZY (the page leaves; [ThreadBlockedEverywhere] was emitted).
  Future<ThreadReady?> _afterBlockChange(
    ChatConversation? conversation,
    bool everywhere,
    Emitter<ThreadState> emit,
  ) async {
    var current = state;
    if (current is! ThreadReady) return null;
    if (everywhere) {
      _timer?.cancel();
      _timer = null;
      emit(
        ThreadBlockedEverywhere(
          ThreadReady(
            conversation: current.conversation,
            messages: current.messages,
            tick: current.tick,
          ),
        ),
      );
      return null;
    }
    final fresh = conversation ?? await _getConversation(_conversationId!);
    current = state;
    if (current is! ThreadReady) return null;
    return ThreadReady(
      conversation: fresh,
      messages: current.messages,
      olderBeforeId: current.olderBeforeId,
      loadingOlder: current.loadingOlder,
      olderFailure: current.olderFailure,
      tick: current.tick,
    );
  }

  void _emitActionFailed(
    Emitter<ThreadState> emit,
    ThreadAction action,
    Failure failure,
  ) {
    final current = state;
    if (current is! ThreadReady) return;
    emit(
      ThreadActionFailed(
        ThreadReady(
          conversation: current.conversation,
          messages: current.messages,
          olderBeforeId: current.olderBeforeId,
          loadingOlder: current.loadingOlder,
          olderFailure: current.olderFailure,
          tick: current.tick,
        ),
        action: action,
        actionFailure: failure,
      ),
    );
  }

  ThreadReady _withBusy(ThreadReady from, ThreadBusy busy) => ThreadReady(
    conversation: from.conversation,
    messages: from.messages,
    olderBeforeId: from.olderBeforeId,
    loadingOlder: from.loadingOlder,
    olderFailure: from.olderFailure,
    busy: busy,
    shortfall: from.shortfall,
    tick: from.tick,
  );

  /// Reloads the conversation to show the allowance and blocks as they are
  /// now. Keeps what is shown when it fails.
  Future<void> _reloadConversation(Emitter<ThreadState> emit) async {
    final id = _conversationId;
    if (id == null) return;
    try {
      final conversation = await _getConversation(id);
      final current = state;
      if (isClosed || current is! ThreadReady) return;
      emit(
        ThreadReady(
          conversation: conversation,
          messages: current.messages,
          olderBeforeId: current.olderBeforeId,
          loadingOlder: current.loadingOlder,
          olderFailure: current.olderFailure,
          busy: current.busy,
          failure: current.failure,
          shortfall: current.shortfall,
          tick: current.tick,
        ),
      );
    } on Failure {
      // Keep what is shown.
    }
  }

  /// The server answered and refused: the same request would be refused
  /// again, so its idempotency key is dropped.
  static bool _isDefinitive(Failure failure) {
    final status = failure.statusCode;
    return status != null &&
        status >= 400 &&
        status < 500 &&
        status != 408 &&
        status != 429;
  }

  /// 422 on `coins`, 402 or a stated shortfall: the balance is too low.
  static bool _isShortfall(Failure failure) =>
      failure.fieldErrors.containsKey('coins') ||
      failure.statusCode == 402 ||
      failure.requiredCoins != null;

  @override
  Future<void> close() async {
    _timer?.cancel();
    await _changes?.cancel();
    return super.close();
  }
}
