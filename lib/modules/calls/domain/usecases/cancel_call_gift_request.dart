import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// The callee withdraws her own pending gift request.
class CancelCallGiftRequest {
  const CancelCallGiftRequest(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id, int requestId) =>
      _repository.cancelGiftRequest(id, requestId);
}
