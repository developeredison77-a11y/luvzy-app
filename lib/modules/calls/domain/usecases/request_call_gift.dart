import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

/// The callee asks the caller for the catalog gift [giftId].
class RequestCallGift {
  const RequestCallGift(this._repository);

  final CallRepository _repository;

  Future<CallRecord> call(int id, {required int giftId}) =>
      _repository.requestGift(id, giftId: giftId);
}
