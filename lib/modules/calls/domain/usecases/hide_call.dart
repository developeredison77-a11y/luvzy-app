import '../repositories/call_repository.dart';

class HideCall {
  const HideCall(this._repository);

  final CallRepository _repository;

  Future<void> call(int id) => _repository.hide(id);
}
