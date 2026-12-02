import '../../../../core/utils/uuid.dart';
import '../entities/call_record.dart';
import '../entities/call_target.dart';
import '../repositories/call_repository.dart';

/// Places a call on the server (`POST /calls`) with a fresh idempotency key
/// per request, so a retried request never places a second call.
///
/// Screens of other modules do not call this directly: they hand a
/// `StartCallRequest` to the calls start flow (`startCall` in
/// `live_call/presentation/start_call.dart`), which confirms, checks
/// permissions, opens the live call screen and then uses this.
class StartCall {
  const StartCall(this._repository);

  final CallRepository _repository;

  Future<CallSession> call({
    required CallType type,
    required CallTarget target,
  }) =>
      _repository.create(type: type, target: target, idempotencyKey: uuidV4());
}
