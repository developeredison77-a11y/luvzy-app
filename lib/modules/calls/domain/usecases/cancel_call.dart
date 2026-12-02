import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// Withdraws an outgoing call that is still ringing.
class CancelCall {
  const CancelCall(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id) => _repository.cancel(id);
}
