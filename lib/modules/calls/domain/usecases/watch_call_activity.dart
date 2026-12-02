import '../entities/call_activity.dart';
import '../repositories/call_repository.dart';

/// Call activity for other modules: balance reports during a call (wallet,
/// header), finished calls (wallet refresh, call log) and incoming-ring
/// changes (the host's online status).
class WatchCallActivity {
  const WatchCallActivity(this._repository);

  final CallRepository _repository;

  Stream<CallActivity> call() => _repository.watchActivity();
}
