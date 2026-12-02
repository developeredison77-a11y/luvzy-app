import '../entities/chat_conversation.dart';
import '../repositories/chat_repository.dart';

/// Buys the next message package with coins at the price the member saw.
class PurchaseChatExtension {
  const PurchaseChatExtension(this._repository);

  final ChatRepository _repository;

  Future<ChatConversation> call(
    int conversationId, {
    required String idempotencyKey,
    int? expectedCoins,
  }) => _repository.purchaseExtension(
    conversationId,
    idempotencyKey: idempotencyKey,
    expectedCoins: expectedCoins,
  );
}
