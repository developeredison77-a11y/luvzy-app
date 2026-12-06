import 'dart:async';

import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/call_activity.dart';
import '../../domain/entities/call_config.dart';
import '../../domain/entities/call_record.dart';
import '../../domain/entities/call_target.dart';
import '../../domain/entities/callable_profile.dart';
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
  Future<CallRecord> sendGift(
    int id, {
    required int coins,
    required String idempotencyKey,
  }) => guardApi(
    () async => CallModels.callResponse(
      await _remote.sendGift(id, {
        'coins': coins,
        'idempotency_key': idempotencyKey,
      }),
    ),
  );

  @override
  Future<CallRecord> requestGift(int id, {required int coins}) => guardApi(
    () async => CallModels.callResponse(await _remote.requestGift(id, coins)),
  );

  @override
  Future<CallRecord> acceptGiftRequest(
    int id,
    int requestId, {
    int? coins,
    required String idempotencyKey,
  }) => guardApi(
    () async => CallModels.callResponse(
      await _remote.acceptGiftRequest(id, requestId, {
        if (coins != null) 'coins': coins,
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
  Future<List<CallableProfile>> callableProfiles() async {
    final video = await guardApi(
      () async => CallModels.profiles(
        await _remote.randomCallProfiles('video'),
        video: true,
      ),
    );
    List<CallableProfile> audio;
    try {
      audio = CallModels.profiles(
        await _remote.randomCallProfiles('audio'),
        video: false,
      );
    } on ApiException {
      // The audio list is optional; video hosts still show.
      audio = const [];
    }
    final merged = <String, CallableProfile>{
      for (final profile in video) profile.profileKey: profile,
    };
    for (final profile in audio) {
      final existing = merged[profile.profileKey];
      merged[profile.profileKey] = existing == null
          ? profile
          : CallModels.merge(existing, profile);
    }
    return merged.values.toList(growable: false);
  }

  @override
  Stream<void> watchChanges() =>
      _realtime.changesOf(const {RealtimeResource.calls});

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
