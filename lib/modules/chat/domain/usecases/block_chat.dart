import '../entities/chat_block.dart';
import '../repositories/chat_repository.dart';

/// Blocks the other member from a conversation: messages only, or on LUVZY.
class BlockChat {
  const BlockChat(this._repository);

  final ChatRepository _repository;

  Future<ChatBlockResult> call(int conversationId, ChatBlockScope scope) =>
      _repository.block(conversationId, scope);
}
