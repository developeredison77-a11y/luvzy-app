import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

class RejectCall {
  const RejectCall(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id) => _repository.reject(id);
}
