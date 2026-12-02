import '../entities/chat_pages.dart';
import '../repositories/chat_repository.dart';

/// One page of the member's conversations, newest first.
class GetConversations {
  const GetConversations(this._repository);

  final ChatRepository _repository;

  Future<ConversationsPage> call({
    String search = '',
    int page = 1,
    int perPage = 20,
  }) => _repository.conversations(search: search, page: page, perPage: perPage);
}
