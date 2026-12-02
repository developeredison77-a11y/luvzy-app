import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// Ends an answered call; [reason] is `hangup` or `connection_lost`.
class EndCall {
  const EndCall(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id, {String reason = 'hangup'}) =>
      _repository.end(id, reason: reason);
}
