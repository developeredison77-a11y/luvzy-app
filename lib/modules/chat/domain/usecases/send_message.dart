import '../entities/chat_message.dart';
import '../repositories/chat_repository.dart';

/// Sends a message. A retry of the same draft reuses [idempotencyKey], so
/// the server never stores it twice.
class SendMessage {
  const SendMessage(this._repository);

  final ChatRepository _repository;

  Future<ChatMessage> call(
    int conversationId, {
    required String body,
    required String idempotencyKey,
    int? expectedPackageCoins,
  }) => _repository.send(
    conversationId,
    body: body,
    idempotencyKey: idempotencyKey,
    expectedPackageCoins: expectedPackageCoins,
  );
}
