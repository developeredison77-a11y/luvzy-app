import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

class SupportRemoteDataSource {
  const SupportRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /documents/faq` (public, no token).
  Future<Map<String, Object?>> faq() =>
      _api.get(ApiSupport.document(ApiSupport.documentFaq), auth: false);

  /// `GET /support/requests`.
  Future<Map<String, Object?>> requests() =>
      _api.get(ApiSupport.supportRequests);

  /// `POST /support/requests {topic, subject, message}` (5 a minute).
  Future<Map<String, Object?>> create({
    required String topic,
    required String subject,
    required String message,
  }) => _api.post(
    ApiSupport.supportRequests,
    body: {'topic': topic, 'subject': subject, 'message': message},
  );

  /// `GET /support/requests/{reference}`.
  Future<Map<String, Object?>> thread(String reference) =>
      _api.get(ApiSupport.supportRequest(Uri.encodeComponent(reference)));

  /// `POST /support/requests/{reference}/messages {body}` (10 a minute).
  Future<Map<String, Object?>> send(String reference, String body) => _api.post(
    ApiSupport.supportRequestMessages(Uri.encodeComponent(reference)),
    body: {'body': body},
  );

  /// `PATCH /support/requests/{reference}/read`.
  Future<Map<String, Object?>> markRead(String reference) =>
      _api.patch(ApiSupport.supportRequestRead(Uri.encodeComponent(reference)));
}
