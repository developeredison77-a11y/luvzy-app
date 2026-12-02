import '../repositories/support_repository.dart';

/// Marks the team's replies on a request as read.
class MarkSupportRequestRead {
  const MarkSupportRequestRead(this._repository);

  final SupportRepository _repository;

  Future<void> call(String reference) => _repository.markRead(reference);
}
