import '../repositories/chat_repository.dart';

/// Unread incoming messages across all conversations (the shell's badge).
class GetChatUnreadCount {
  const GetChatUnreadCount(this._repository);

  final ChatRepository _repository;

  Future<int> call() => _repository.unreadCount();
}
