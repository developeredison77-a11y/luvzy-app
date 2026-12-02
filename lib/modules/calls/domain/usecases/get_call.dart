import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

class GetCall {
  const GetCall(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id) => _repository.get(id);
}
