import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// The caller answers a gift request: [accept] (the gift as asked, never
/// another one) or [decline].
class RespondToCallGiftRequest {
  const RespondToCallGiftRequest(this._repository);

  final CallRepository _repository;

  Future<CallRecord> accept(
    int id,
    int requestId, {
    required String idempotencyKey,
  }) => _repository.acceptGiftRequest(
    id,
    requestId,
    idempotencyKey: idempotencyKey,
  );

  Future<CallRecord> decline(int id, int requestId) =>
      _repository.declineGiftRequest(id, requestId);
}
