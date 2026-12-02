import '../entities/chat_conversation.dart';
import '../repositories/chat_repository.dart';

/// Opens (creating it when needed) the conversation with a member. Used by
/// the thread page and by other modules that start a chat.
class OpenConversation {
  const OpenConversation(this._repository);

  final ChatRepository _repository;

  Future<ChatConversation> call(int participantId) =>
      _repository.open(participantId);
}
