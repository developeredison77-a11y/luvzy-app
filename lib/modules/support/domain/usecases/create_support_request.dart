import '../entities/support_request.dart';
import '../entities/support_rules.dart';
import '../repositories/support_repository.dart';

/// Sends a new contact request (subject cleaned as the server stores it,
/// message trimmed). Check [SupportRules.validate] first.
class CreateSupportRequest {
  const CreateSupportRequest(this._repository);

  final SupportRepository _repository;

  Future<SupportThread> call({
    required SupportTopic topic,
    required String subject,
    required String message,
  }) => _repository.create(
    topic: topic,
    subject: SupportRules.cleanSubject(subject),
    message: message.trim(),
  );
}
