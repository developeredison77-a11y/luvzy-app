import '../entities/chat_pages.dart';
import '../repositories/chat_repository.dart';

class GetMessages {
  const GetMessages(this._repository);

  final ChatRepository _repository;

  Future<MessagesPage> call(
    int conversationId, {
    int? afterId,
    int? beforeId,
    int limit = 50,
  }) => _repository.messages(
    conversationId,
    afterId: afterId,
    beforeId: beforeId,
    limit: limit,
  );
}
