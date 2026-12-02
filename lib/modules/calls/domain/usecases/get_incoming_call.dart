import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

class GetIncomingCall {
  const GetIncomingCall(this._repository);

  final CallRepository _repository;

  Future<CallRecord?> call() => _repository.incoming();
}
