import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../../../domain/entities/chat_message.dart';

/// Messages asked for per page.
const threadPageSize = 50;

/// What the member is waiting for in a thread.
enum ThreadBusy { idle, sending, buying, blocking, unblocking }

/// What a failed one-off action was.
enum ThreadAction { block, unblock }

sealed class ThreadState extends Equatable {
  const ThreadState();

  @override
  List<Object?> get props => [];
}

final class ThreadInitial extends ThreadState {
  const ThreadInitial();
}

/// Opening the conversation and loading its messages.
final class ThreadLoading extends ThreadState {
  const ThreadLoading();
}

/// The conversation could not be opened or loaded.
final class ThreadFailure extends ThreadState {
  const ThreadFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The conversation and its messages (oldest first).
class ThreadReady extends ThreadState {
  const ThreadReady({
    required this.conversation,
    required this.messages,
    this.olderBeforeId,
    this.loadingOlder = false,
    this.olderFailure,
    this.busy = ThreadBusy.idle,
    this.failure,
    this.shortfall = false,
    this.tick = 0,
  });

  final ChatConversation conversation;
  final List<ChatMessage> messages;

  /// Pass as `before_id` to load older messages; null when there are none.
  final int? olderBeforeId;
  final bool loadingOlder;

  /// Why the last older page failed. While set, older messages stop loading
  /// by themselves until the member taps Try again.
  final Failure? olderFailure;
  final ThreadBusy busy;

  /// Why the last send or purchase failed, shown under the composer until
  /// the member edits the draft.
  final Failure? failure;

  /// The last extension purchase failed because the balance is too low.
  final bool shortfall;

  /// Bumped when messages are appended so the page can scroll down.
  final int tick;

  bool get hasOlder => olderBeforeId != null;

  int get lastId => messages.isEmpty ? 0 : messages.last.id;

  @override
  List<Object?> get props => [
    conversation,
    messages,
    olderBeforeId,
    loadingOlder,
    olderFailure,
    busy,
    failure,
    shortfall,
    tick,
  ];
}

/// Same thread, with [from]'s values; the subclasses below are one-off
/// outcomes the page reacts to (toast, clear the field, leave).
final class ThreadMessageSent extends ThreadReady {
  ThreadMessageSent(ThreadReady from)
    : super(
        conversation: from.conversation,
        messages: from.messages,
        olderBeforeId: from.olderBeforeId,
        loadingOlder: from.loadingOlder,
        olderFailure: from.olderFailure,
        busy: from.busy,
        failure: from.failure,
        shortfall: from.shortfall,
        tick: from.tick,
      );
}

/// A message package was bought; [messages] were added to the allowance.
final class ThreadExtensionBought extends ThreadReady {
  ThreadExtensionBought(ThreadReady from, {required this.messagesAdded})
    : super(
        conversation: from.conversation,
        messages: from.messages,
        olderBeforeId: from.olderBeforeId,
        loadingOlder: from.loadingOlder,
        olderFailure: from.olderFailure,
        busy: from.busy,
        failure: from.failure,
        shortfall: from.shortfall,
        tick: from.tick,
      );

  final int messagesAdded;

  @override
  List<Object?> get props => [...super.props, messagesAdded];
}

/// Messages from the member were blocked (messages-only block).
final class ThreadMessagesBlocked extends ThreadReady {
  ThreadMessagesBlocked(ThreadReady from)
    : super(
        conversation: from.conversation,
        messages: from.messages,
        olderBeforeId: from.olderBeforeId,
        loadingOlder: from.loadingOlder,
        olderFailure: from.olderFailure,
        busy: from.busy,
        failure: from.failure,
        shortfall: from.shortfall,
        tick: from.tick,
      );
}

final class ThreadMessagesUnblocked extends ThreadReady {
  ThreadMessagesUnblocked(ThreadReady from)
    : super(
        conversation: from.conversation,
        messages: from.messages,
        olderBeforeId: from.olderBeforeId,
        loadingOlder: from.loadingOlder,
        olderFailure: from.olderFailure,
        busy: from.busy,
        failure: from.failure,
        shortfall: from.shortfall,
        tick: from.tick,
      );
}

/// The member is blocked on LUVZY: the conversation is gone for both, so
/// the page leaves it.
final class ThreadBlockedEverywhere extends ThreadReady {
  ThreadBlockedEverywhere(ThreadReady from)
    : super(
        conversation: from.conversation,
        messages: from.messages,
        olderBeforeId: from.olderBeforeId,
        loadingOlder: from.loadingOlder,
        olderFailure: from.olderFailure,
        busy: from.busy,
        failure: from.failure,
        shortfall: from.shortfall,
        tick: from.tick,
      );
}

/// A block or unblock request failed.
final class ThreadActionFailed extends ThreadReady {
  ThreadActionFailed(
    ThreadReady from, {
    required this.action,
    required this.actionFailure,
  }) : super(
         conversation: from.conversation,
         messages: from.messages,
         olderBeforeId: from.olderBeforeId,
         loadingOlder: from.loadingOlder,
         olderFailure: from.olderFailure,
         busy: from.busy,
         failure: from.failure,
         shortfall: from.shortfall,
         tick: from.tick,
       );

  final ThreadAction action;
  final Failure actionFailure;

  @override
  List<Object?> get props => [...super.props, action, actionFailure];
}
