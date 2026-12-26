import '../entities/call_record.dart';
import '../entities/random_match.dart';
import '../repositories/call_repository.dart';

/// Re-checks, just before the call is placed, that the matched host
/// (identified by its [matchToken]) can still be called and that the member can pay. Throws
/// `Failure` with code `matched_host_unavailable` (409) or an
/// insufficient-coins 422.
class ConfirmRandomMatch {
  const ConfirmRandomMatch(this._repository);

  final CallRepository _repository;

  Future<RandomMatch> call({
    required CallType type,
    required String matchToken,
  }) => _repository.randomMatch(type: type, matchToken: matchToken);
}
