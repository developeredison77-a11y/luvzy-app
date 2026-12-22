import '../repositories/call_repository.dart';

/// Clears the member's finished calls up to [upToId] from their history and
/// returns the server's `cleared_through_id`.
class ClearCallHistory {
  const ClearCallHistory(this._repository);

  final CallRepository _repository;

  Future<int> call(int upToId) => _repository.clearHistory(upToId);
}
