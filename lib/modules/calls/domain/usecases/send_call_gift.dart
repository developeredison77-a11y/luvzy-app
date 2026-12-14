import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// Sends the catalog gift [giftId] from the caller to the callee during an
/// ongoing call. [expectedCoins] is the price the member saw; the server
/// refuses when it changed. [idempotencyKey] is reused only to retry the same
/// attempt.
class SendCallGift {
  const SendCallGift(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(
    int id, {
    required int giftId,
    required int expectedCoins,
    required String idempotencyKey,
  }) => _repository.sendGift(
    id,
    giftId: giftId,
    expectedCoins: expectedCoins,
    idempotencyKey: idempotencyKey,
  );
}
