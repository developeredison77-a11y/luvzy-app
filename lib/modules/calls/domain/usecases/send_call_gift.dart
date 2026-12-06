import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// Sends coins from the caller to the callee during an ongoing call.
/// [idempotencyKey] is reused only to retry the same attempt.
class SendCallGift {
  const SendCallGift(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(
    int id, {
    required int coins,
    required String idempotencyKey,
  }) => _repository.sendGift(id, coins: coins, idempotencyKey: idempotencyKey);
}
