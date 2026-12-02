import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

class RenewCallToken {
  const RenewCallToken(this._repository);

  final CallRepository _repository;

  Future<RtcCredentials> call(int id) => _repository.token(id);
}
