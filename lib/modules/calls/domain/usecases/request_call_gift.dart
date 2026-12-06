import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// The callee asks the caller for a gift of [coins].
class RequestCallGift {
  const RequestCallGift(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id, {required int coins}) =>
      _repository.requestGift(id, coins: coins);
}
