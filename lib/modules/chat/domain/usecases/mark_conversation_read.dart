import '../repositories/chat_repository.dart';

class MarkConversationRead {
  const MarkConversationRead(this._repository);

  final ChatRepository _repository;

  Future<int> call(int conversationId, {int? throughId}) =>
      _repository.markRead(conversationId, throughId: throughId);
}
