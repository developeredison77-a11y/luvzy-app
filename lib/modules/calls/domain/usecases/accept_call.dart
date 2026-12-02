import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

class AcceptCall {
  const AcceptCall(this._repository);

  final CallRepository _repository;

  Future<CallSession> call(int id) => _repository.accept(id);
}
