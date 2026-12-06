import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// The caller answers a gift request: [accept] (optionally with another
/// amount) or [decline].
class RespondToCallGiftRequest {
  const RespondToCallGiftRequest(this._repository);

  final CallRepository _repository;

  Future<CallRecord> accept(
    int id,
    int requestId, {
    int? coins,
    required String idempotencyKey,
  }) => _repository.acceptGiftRequest(
    id,
    requestId,
    coins: coins,
    idempotencyKey: idempotencyKey,
  );

  Future<CallRecord> decline(int id, int requestId) =>
      _repository.declineGiftRequest(id, requestId);
}
