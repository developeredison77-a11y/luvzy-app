import 'dart:async';

import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/call_activity.dart';
import '../../domain/entities/call_config.dart';
import '../../domain/entities/call_record.dart';
import '../../domain/entities/call_target.dart';
import '../../domain/entities/gift_catalog_item.dart';
import '../../domain/entities/random_match.dart';
import '../../domain/repositories/call_repository.dart';
import '../datasources/call_remote_data_source.dart';
import '../models/call_models.dart';

class CallRepositoryImpl implements CallRepository {
  CallRepositoryImpl({
    required CallRemoteDataSource remote,
    required RealtimeHub realtime,
  }) : _remote = remote,
       _realtime = realtime;

  final CallRemoteDataSource _remote;
  final RealtimeHub _realtime;
  final _activity = StreamController<CallActivity>.broadcast();
  Future<CallConfig>? _config;
  String? _role;

  @override
  Future<CallConfig> config({bool refresh = false}) {
    final cached = _config;
    if (cached != null && !refresh) return cached;
    final future = guardApi(
      () async => CallModels.config(await _remote.config()),
    );
    _config = future;
    // A failed answer is not kept: the next caller asks again.
    future.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_config, future)) _config = null;
      },
    );
    return future;
  }

  @override
  Future<CallSession> create({
    required CallType type,
    required CallTarget target,
    required String idempotencyKey,
  }) => guardApi(() async {
    final response = await _remote.create({
      'type': type.name,
      'idempotency_key': idempotencyKey,
      if (target.profileKey != null) 'profile_key': target.profileKey,
      if (target.calleeId != null) 'callee_id': target.calleeId,
      if (target.random) 'random': true,
    });
    return CallModels.sessionResponse(response);
  });

  @override
  Future<RandomMatch> randomMatch({
    required CallType type,
    List<String> exclude = const [],
    String? matchToken,
  }) => guardApi(
    () async => CallModels.randomMatch(
      await _remote.randomMatch({
        'type': type.name,
        'exclude': exclude,
        if (matchToken != null) 'match_token': matchToken,
      }),
      type,
    ),
  );

  @override
  Future<CallRecord?> incoming() => guardApi(() async {
    final data = (await _remote.incoming())['data'];
    return data is Map ? CallModels.call(data) : null;
  });

  @override
  Future<CallRecord> get(int id) =>
      guardApi(() async => CallModels.callResponse(await _remote.get(id)));

  @override
  Future<CallSession> accept(int id) => guardApi(
    () async => CallModels.sessionResponse(await _remote.accept(id)),
  );

  @override
  Future<CallRecord> reject(int id) =>
      guardApi(() async => CallModels.callResponse(await _remote.reject(id)));

  @override
  Future<CallRecord> cancel(int id) =>
      guardApi(() async => CallModels.callResponse(await _remote.cancel(id)));

  @override
  Future<CallRecord> heartbeat(int id) => guardApi(
    () async => CallModels.callResponse(await _remote.heartbeat(id)),
  );

  @override
  Future<CallRecord> end(int id, {String reason = 'hangup'}) => guardApi(
    () async => CallModels.callResponse(await _remote.end(id, reason)),
  );

  @override
  Future<CallRecord> rate(int id, {required int stars, String? comment}) =>
      guardApi(
        () async => CallModels.callResponse(
          await _remote.rate(id, {
            'stars': stars,
            if (comment != null && comment.isNotEmpty) 'comment': comment,
          }),
        ),
      );

  @override
  Future<CallRecord> skipRating(int id) => guardApi(
    () async => CallModels.callResponse(await _remote.skipRating(id)),
  );

  @override
  Future<List<GiftCatalogItem>> giftCatalog() =>
      guardApi(() async => CallModels.giftCatalog(await _remote.giftCatalog()));

  @override
  Future<CallRecord> sendGift(
    int id, {
    required int giftId,
    required int expectedCoins,
    required String idempotencyKey,
  }) => guardApi(
    () async => CallModels.callResponse(
      await _remote.sendGift(id, {
        'gift_id': giftId,
        'expected_coins': expectedCoins,
        'idempotency_key': idempotencyKey,
      }),
    ),
  );

  @override
  Future<CallRecord> requestGift(int id, {required int giftId}) => guardApi(
    () async => CallModels.callResponse(await _remote.requestGift(id, giftId)),
  );

  @override
  Future<CallRecord> acceptGiftRequest(
    int id,
    int requestId, {
    required String idempotencyKey,
  }) => guardApi(
    () async => CallModels.callResponse(
      await _remote.acceptGiftRequest(id, requestId, {
        'idempotency_key': idempotencyKey,
      }),
    ),
  );

  @override
  Future<CallRecord> declineGiftRequest(int id, int requestId) => guardApi(
    () async => CallModels.callResponse(
      await _remote.declineGiftRequest(id, requestId),
    ),
  );

  @override
  Future<CallRecord> cancelGiftRequest(int id, int requestId) => guardApi(
    () async =>
        CallModels.callResponse(await _remote.cancelGiftRequest(id, requestId)),
  );

  @override
  Future<RtcCredentials> token(int id) => guardApi(() async {
    final data = asMap((await _remote.token(id))['data']);
    return CallModels.rtc(data['rtc']);
  });

  @override
  Future<CallsPage> history({int page = 1}) =>
      guardApi(() async => CallModels.page(await _remote.history(page)));

  @override
  Future<void> hide(int id) => guardApi(() => _remote.hide(id));

  @override
  Future<int> clearHistory(int upToId) => guardApi(() async {
    final data = asMap((await _remote.clearHistory(upToId))['data']);
    return asInt(data['cleared_through_id'], upToId);
  });

  @override
  Stream<void> watchChanges() =>
      _realtime.changesOf(const {RealtimeResource.calls}, ownChannelOnly: true);

  @override
  bool get isLive => _realtime.isLive;

  @override
  Stream<CallActivity> watchActivity() => _activity.stream;

  @override
  void reportActivity(CallActivity activity) {
    if (!_activity.isClosed) _activity.add(activity);
  }

  @override
  String? get memberRole => _role;

  @override
  void updateSession(String? role) {
    if (role != _role || role == null) _config = null;
    _role = role;
  }

  Future<void> dispose() => _activity.close();
}
