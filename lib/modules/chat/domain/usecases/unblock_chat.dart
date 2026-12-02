import '../entities/chat_block.dart';
import '../repositories/chat_repository.dart';

/// Removes the viewer's messages block from a conversation.
class UnblockChat {
  const UnblockChat(this._repository);

  final ChatRepository _repository;

  Future<ChatBlockResult> call(int conversationId) =>
      _repository.unblock(conversationId);
}
