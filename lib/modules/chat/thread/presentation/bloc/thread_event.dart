import 'package:equatable/equatable.dart';

import '../../../domain/entities/chat_block.dart';

sealed class ThreadEvent extends Equatable {
  const ThreadEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened. Give [conversationId], or [participantId] to open (or
/// create) the conversation with that member first.
final class ThreadStarted extends ThreadEvent {
  const ThreadStarted({this.conversationId, this.participantId});

  final int? conversationId;
  final int? participantId;

  @override
  List<Object?> get props => [conversationId, participantId];
}

/// Retry after the conversation could not be loaded.
final class ThreadRetried extends ThreadEvent {
  const ThreadRetried();
}

/// The thread is (or is no longer) in front of the member: on screen, with
/// the app in the foreground. Polling and marking messages read only run
/// while it is.
final class ThreadForegroundChanged extends ThreadEvent {
  const ThreadForegroundChanged({required this.foreground});

  final bool foreground;

  @override
  List<Object?> get props => [foreground];
}

/// Look for new messages and a changed allowance (poll tick, realtime
/// change, after a report).
final class ThreadRefreshRequested extends ThreadEvent {
  const ThreadRefreshRequested();
}

final class ThreadOlderRequested extends ThreadEvent {
  const ThreadOlderRequested();
}

final class ThreadSendRequested extends ThreadEvent {
  const ThreadSendRequested(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

/// The member edited the draft: the last send problem no longer applies.
final class ThreadDraftChanged extends ThreadEvent {
  const ThreadDraftChanged();
}

/// Buy the next message package at the price on screen.
final class ThreadExtensionRequested extends ThreadEvent {
  const ThreadExtensionRequested();
}

final class ThreadBlockRequested extends ThreadEvent {
  const ThreadBlockRequested(this.scope);

  final ChatBlockScope scope;

  @override
  List<Object?> get props => [scope];
}

final class ThreadUnblockRequested extends ThreadEvent {
  const ThreadUnblockRequested();
}
