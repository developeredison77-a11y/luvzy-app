import '../entities/chat_activity.dart';
import '../repositories/chat_repository.dart';

/// Publishes [ChatActivity] for `WatchChatActivity` listeners.
class ReportChatActivity {
  const ReportChatActivity(this._repository);

  final ChatRepository _repository;

  void call(ChatActivity activity) => _repository.reportActivity(activity);
}
