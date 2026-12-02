import '../entities/chat_conversation.dart';
import '../repositories/chat_repository.dart';

class GetConversation {
  const GetConversation(this._repository);

  final ChatRepository _repository;

  Future<ChatConversation> call(int id) => _repository.conversation(id);
}
