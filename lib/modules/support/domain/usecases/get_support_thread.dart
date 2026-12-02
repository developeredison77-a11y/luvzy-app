import '../entities/support_request.dart';
import '../repositories/support_repository.dart';

/// One contact request with its latest messages.
class GetSupportThread {
  const GetSupportThread(this._repository);

  final SupportRepository _repository;

  Future<SupportThread> call(String reference) => _repository.thread(reference);
}
