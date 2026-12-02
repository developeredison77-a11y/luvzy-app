import '../entities/chat_activity.dart';
import '../repositories/chat_repository.dart';

/// Chat activity for other modules: coins spent on messages (wallet and
/// header reload their balance).
class WatchChatActivity {
  const WatchChatActivity(this._repository);

  final ChatRepository _repository;

  Stream<ChatActivity> call() => _repository.watchActivity();
}
