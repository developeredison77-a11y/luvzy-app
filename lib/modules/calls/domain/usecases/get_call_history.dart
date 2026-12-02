import '../entities/call_record.dart';
import '../repositories/call_repository.dart';

class GetCallHistory {
  const GetCallHistory(this._repository);

  final CallRepository _repository;

  Future<CallsPage> call({int page = 1}) => _repository.history(page: page);
}
