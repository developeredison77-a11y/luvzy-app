import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'support_models.dart';

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => SupportRepository(ref.watch(customerApiProvider)),
);

/// The signed-in member's contact requests (`/support/requests*`), addressed
/// by their public reference.
class SupportRepository {
  const SupportRepository(this._api);
  final CustomerApi _api;

  String _path(String reference) =>
      '/support/requests/${Uri.encodeComponent(reference)}';

  /// `GET /support/requests`, latest activity first.
  Future<List<SupportRequestSummary>> requests() async {
    final response = await _api.get('/support/requests');
    return asList(response['data'])
        .map(SupportRequestSummary.fromJson)
        .where((item) => item.reference.isNotEmpty)
        .toList(growable: false);
  }

  /// `POST /support/requests`.
  Future<SupportThread> create({
    required String topic,
    required String subject,
    required String message,
  }) async {
    final response = await _api.post(
      '/support/requests',
      body: {
        'topic': topic,
        'subject': subject.trim(),
        'message': message.trim(),
      },
    );
    return SupportThread.fromJson(response['data']);
  }

  /// `GET /support/requests/{reference}`.
  Future<SupportThread> thread(String reference) async =>
      SupportThread.fromJson((await _api.get(_path(reference)))['data']);

  /// `POST /support/requests/{reference}/messages`.
  Future<SupportMessage> send(String reference, String body) async {
    final response = await _api.post(
      '${_path(reference)}/messages',
      body: {'body': body.trim()},
    );
    return SupportMessage.fromJson(response['data']);
  }

  /// `PATCH /support/requests/{reference}/read`: marks the team's replies as
  /// read.
  Future<int> markRead(String reference) async {
    final response = await _api.patch('${_path(reference)}/read');
    return asInt(response['read_count']);
  }
}
