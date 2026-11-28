import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'call_models.dart';

final callRepositoryProvider = Provider<CallRepository>(
  (ref) => CallRepository(ref.watch(customerApiProvider)),
);

class CallRepository {
  const CallRepository(this._api);
  final CustomerApi _api;

  Future<CallConfig> config() async =>
      CallConfig.fromJson(await _api.get('/calls/config'));

  Future<CallSession> create({
    required CallType type,
    required CallTarget target,
    required String idempotencyKey,
  }) async {
    final response = await _api.post(
      '/calls',
      body: {
        'type': type.name,
        'idempotency_key': idempotencyKey,
        if (target.profileKey != null) 'profile_key': target.profileKey,
        if (target.calleeId != null) 'callee_id': target.calleeId,
        if (target.random) 'random': true,
      },
    );
    return _session(response);
  }

  /// The newest unexpired ringing call for the signed-in callee, if any.
  Future<CallPayload?> incoming() async {
    final data = (await _api.get('/calls/incoming'))['data'];
    return data is Map ? _parse(data) : null;
  }

  Future<CallPayload> get(int id) async => _call(await _api.get('/calls/$id'));

  Future<CallSession> accept(int id) async =>
      _session(await _api.post('/calls/$id/accept'));

  Future<CallPayload> reject(int id) async =>
      _call(await _api.post('/calls/$id/reject'));

  Future<CallPayload> cancel(int id) async =>
      _call(await _api.post('/calls/$id/cancel'));

  Future<CallPayload> heartbeat(int id) async =>
      _call(await _api.post('/calls/$id/heartbeat'));

  Future<CallPayload> end(int id, {String reason = 'hangup'}) async =>
      _call(await _api.post('/calls/$id/end', body: {'reason': reason}));

  Future<RtcCredentials> token(int id) async {
    final data = asMap((await _api.post('/calls/$id/token'))['data']);
    return RtcCredentials.fromJson(data['rtc']);
  }

  Future<CallsPage> history({int page = 1}) async {
    final response = await _api.get('/calls', query: {'page': page});
    final meta = asMap(response['meta']);
    return CallsPage(
      items: asList(
        response['data'],
      ).whereType<Map>().map((item) => _parse(item)).toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
    );
  }

  /// Hides a finished call from the member's history
  /// (`DELETE /calls/{id}`). The server refuses (409) while it is still live.
  Future<void> hideCall(int id) async {
    await _api.delete('/calls/$id');
  }

  /// Hosts that are online and callable right now, merged across the video and
  /// audio availability lists (`GET /home/random-call-profiles`).
  Future<List<CallableProfile>> callableProfiles() async {
    final video = await _profiles('video');
    List<CallableProfile> audio;
    try {
      audio = await _profiles('audio');
    } on CustomerApiException {
      audio = const [];
    }
    final merged = <String, CallableProfile>{
      for (final profile in video) profile.profileKey: profile,
    };
    for (final profile in audio) {
      final existing = merged[profile.profileKey];
      merged[profile.profileKey] = existing == null
          ? profile
          : existing.merge(profile);
    }
    return merged.values.toList(growable: false);
  }

  Future<List<CallableProfile>> _profiles(String mode) async {
    final response = await _api.get(
      '/home/random-call-profiles',
      query: {'mode': mode},
    );
    final video = mode == 'video';
    return asList(response['data'])
        .whereType<Map>()
        .map((raw) {
          final item = Map<String, Object?>.from(raw);
          final photo = asStringOrNull(item['photo']);
          return CallableProfile(
            profileKey: asString(item['profile_key']),
            name: asString(item['name'], 'LUVZY member'),
            age: asIntOrNull(item['age']),
            photo: photo == null ? null : _api.resolveUrl(photo),
            videoRate: video
                ? asIntOrNull(item['coins_per_minute_video'])
                : null,
            audioRate: video
                ? null
                : asIntOrNull(item['coins_per_minute_audio']),
            videoAvailable: video,
            audioAvailable: !video,
          );
        })
        .where((profile) => profile.profileKey.isNotEmpty)
        .toList(growable: false);
  }

  CallPayload _call(Map<String, Object?> response) {
    final data = asMap(response['data']);
    return _parse(data['call'] ?? data);
  }

  CallSession _session(Map<String, Object?> response) {
    final data = asMap(response['data']);
    return CallSession(
      call: _parse(data['call']),
      rtc: RtcCredentials.fromJson(data['rtc']),
    );
  }

  CallPayload _parse(Object? json) =>
      CallPayload.fromJson(json, resolveUrl: _api.resolveUrl);
}
