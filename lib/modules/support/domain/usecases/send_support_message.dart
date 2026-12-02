import '../entities/support_request.dart';
import '../repositories/support_repository.dart';

/// Sends the member's reply (trimmed) on a contact request.
class SendSupportMessage {
  const SendSupportMessage(this._repository);

  final SupportRepository _repository;

  Future<SupportMessage> call(String reference, String body) =>
      _repository.send(reference, body.trim());
}
