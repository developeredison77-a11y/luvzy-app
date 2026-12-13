import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// Skips rating a finished call (the caller only).
class SkipCallRating {
  const SkipCallRating(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id) => _repository.skipRating(id);
}
