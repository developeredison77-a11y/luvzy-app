import '../entities/support_request.dart';
import '../repositories/support_repository.dart';

/// The member's contact requests, latest activity first.
class GetSupportRequests {
  const GetSupportRequests(this._repository);

  final SupportRepository _repository;

  Future<List<SupportRequestSummary>> call() => _repository.requests();
}
