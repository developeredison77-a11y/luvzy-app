import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/realtime/reverb_client.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/faq.dart';
import '../../domain/entities/support_request.dart';
import '../../domain/repositories/support_repository.dart';
import '../datasources/support_remote_data_source.dart';
import '../models/support_models.dart';

class SupportRepositoryImpl implements SupportRepository {
  const SupportRepositoryImpl(this._remote, this._realtime, this._socket);

  final SupportRemoteDataSource _remote;
  final RealtimeHub _realtime;
  final ReverbClient _socket;

  @override
  Future<FaqDocument> faq() => guardApi(() async {
    return FaqDocumentModel.fromJson(await _remote.faq());
  });

  @override
  Future<List<SupportRequestSummary>> requests() => guardApi(() async {
    final json = await _remote.requests();
    return asList(json['data'])
        .map(SupportRequestSummaryModel.fromJson)
        .where((item) => item.reference.isNotEmpty)
        .toList(growable: false);
  });

  @override
  Future<SupportThread> create({
    required SupportTopic topic,
    required String subject,
    required String message,
  }) => guardApi(() async {
    final json = await _remote.create(
      topic: topic.wireName,
      subject: subject,
      message: message,
    );
    return SupportThreadModel.fromJson(json['data']);
  });

  @override
  Future<SupportThread> thread(String reference) => guardApi(() async {
    final json = await _remote.thread(reference);
    return SupportThreadModel.fromJson(json['data']);
  });

  @override
  Future<SupportMessage> send(String reference, String body) =>
      guardApi(() async {
        final json = await _remote.send(reference, body);
        return SupportMessageModel.fromJson(json['data']);
      });

  @override
  Future<void> markRead(String reference) =>
      guardApi(() => _remote.markRead(reference));

  @override
  Stream<void> watchChanges() =>
      _realtime.changesOf(const {RealtimeResource.support});

  @override
  bool get isLive => _socket.isConnected;
}
