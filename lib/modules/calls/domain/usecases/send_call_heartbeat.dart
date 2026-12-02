import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// Reports a live call to the server. The answer carries the server's
/// billing and may end the call (for example when coins ran out).
class SendCallHeartbeat {
  const SendCallHeartbeat(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id) => _repository.heartbeat(id);
}
