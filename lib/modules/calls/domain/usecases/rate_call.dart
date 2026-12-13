import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// Rates a finished call (the caller only).
class RateCall {
  const RateCall(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id, {required int stars, String? comment}) =>
      _repository.rate(id, stars: stars, comment: comment);
}
