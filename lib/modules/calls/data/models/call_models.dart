import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/call_config.dart';
import '../../domain/entities/call_gift.dart';
import '../../domain/entities/call_record.dart';
import '../../domain/entities/callable_profile.dart';

/// Maps `/calls` JSON to domain entities. Media URLs are re-rooted on the
/// API origin so authenticated photos reach the same host as the API.
abstract final class CallModels {
  static CallConfig config(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return CallConfig(
      enabled: asBool(data['enabled']),
      appId: asStringOrNull(data['app_id']),
      ringTimeoutSeconds: asInt(data['ring_timeout_seconds'], 45),
      heartbeatIntervalSeconds: asInt(data['heartbeat_interval_seconds'], 15),
    );
  }

  static String? _photo(Object? value) {
    final photo = asStringOrNull(value);
    return photo == null ? null : ApiSupport.resolveMediaUrl(photo);
  }

  static CallPeer peer(Object? json) {
    final map = asMap(json);
    return CallPeer(
      id: asInt(map['id']),
      name: asString(map['name']),
      age: asIntOrNull(map['age']),
      photo: _photo(map['photo']),
      role: asStringOrNull(map['role']),
    );
  }

  static CallBilling billing(Object? json) {
    final map = asMap(json);
    return CallBilling(
      balance: asInt(map['balance']),
      fundedUntil: asDate(map['funded_until']),
      secondsRemaining: asIntOrNull(map['seconds_remaining']),
      lowBalance: asBool(map['low_balance']),
      talkSecondsRemaining: asIntOrNull(map['talk_seconds_remaining']),
      disconnectAt: asDate(map['disconnect_at']),
    );
  }

  static CallGiftRequest? giftRequest(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    final id = asIntOrNull(map['id']);
    if (id == null) return null;
    return CallGiftRequest(
      id: id,
      coins: asInt(map['coins']),
      mine: asBool(map['mine']),
      expiresAt: asDate(map['expires_at']),
      expiresInSeconds: asIntOrNull(map['expires_in_seconds']),
    );
  }

  static CallGiftOptions? giftOptions(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    return CallGiftOptions(
      canSend: asBool(map['can_send']),
      canRequest: asBool(map['can_request']),
      minCoins: asInt(map['min_coins']),
      maxSendable: asInt(map['max_sendable']),
      reserveCoins: asInt(map['reserve_coins']),
      maxCoins: asInt(map['max_coins']),
      packages: asList(
        map['packages'],
      ).map(asIntOrNull).whereType<int>().toList(growable: false),
      cooldownUntil: asDate(map['cooldown_until']),
      limit: switch (asStringOrNull(map['limit'])) {
        'balance' => CallGiftLimit.balance,
        'daily_cap' => CallGiftLimit.dailyCap,
        'pair_cap' => CallGiftLimit.pairCap,
        'paused' => CallGiftLimit.paused,
        _ => null,
      },
      dailyRemaining: asIntOrNull(map['daily_remaining']),
      pairRemaining: asIntOrNull(map['pair_remaining']),
      resetsAt: asDate(map['resets_at']),
    );
  }

  static CallGiftSummary? giftSummary(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    final earnings = map['earnings'];
    return CallGiftSummary(
      coinsSent: asInt(map['coins_sent']),
      coinsReceived: asInt(map['coins_received']),
      earningsPaise: earnings is Map
          ? asIntOrNull(asMap(earnings)['paise'])
          : null,
      earningsAmount: earnings is Map
          ? asStringOrNull(asMap(earnings)['amount'])
          : null,
    );
  }

  static CallRecord call(Object? json) {
    final map = asMap(json);
    final earnings = map['earnings'];
    return CallRecord(
      id: asInt(map['id']),
      type: asString(map['type']) == 'audio' ? CallType.audio : CallType.video,
      mode: asStringOrNull(map['mode']),
      status: CallStatus.parse(map['status']),
      direction: asString(map['direction'], 'outgoing'),
      peer: peer(map['peer']),
      rateCoinsPerMinute: asInt(map['rate_coins_per_minute']),
      isBillable: asBool(map['is_billable']),
      billedMinutes: asInt(map['billed_minutes']),
      coinsCharged: asInt(map['coins_charged']),
      durationSeconds: asInt(map['duration_seconds']),
      createdAt: asDate(map['created_at']),
      ringExpiresAt: asDate(map['ring_expires_at']),
      answeredAt: asDate(map['answered_at']),
      endedAt: asDate(map['ended_at']),
      endReason: asStringOrNull(map['end_reason']),
      billing: map['billing'] is Map ? billing(map['billing']) : null,
      earningsAmount: earnings is Map
          ? asStringOrNull(asMap(earnings)['amount'])
          : null,
      earningsTotalAmount: earnings is Map
          ? asStringOrNull(asMap(earnings)['total_amount'])
          : null,
      gifts: giftSummary(map['gifts']),
      giftOptions: giftOptions(map['gift_options']),
      giftRequest: giftRequest(map['gift_request']),
    );
  }

  static RtcCredentials rtc(Object? json) {
    final map = asMap(json);
    return RtcCredentials(
      appId: asString(map['app_id']),
      channel: asString(map['channel']),
      uid: asInt(map['uid']),
      token: asString(map['token']),
      expiresAt: asDate(map['expires_at']),
    );
  }

  /// `{data: {call: …}}` or `{data: {…call…}}`.
  static CallRecord callResponse(Map<String, Object?> response) {
    final data = asMap(response['data']);
    return call(data['call'] ?? data);
  }

  /// `{data: {call: …, rtc: …}}`.
  static CallSession sessionResponse(Map<String, Object?> response) {
    final data = asMap(response['data']);
    return CallSession(call: call(data['call']), rtc: rtc(data['rtc']));
  }

  static CallsPage page(Map<String, Object?> response) {
    final meta = asMap(response['meta']);
    return CallsPage(
      items: asList(
        response['data'],
      ).whereType<Map>().map(call).toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
    );
  }

  /// One `GET /home/random-call-profiles?mode=…` list. A profile is
  /// available for the [video] or audio mode it was listed under.
  static List<CallableProfile> profiles(
    Map<String, Object?> response, {
    required bool video,
  }) => asList(response['data'])
      .whereType<Map>()
      .map((raw) {
        final item = Map<String, Object?>.from(raw);
        return CallableProfile(
          profileKey: asString(item['profile_key']),
          name: asString(item['name']),
          age: asIntOrNull(item['age']),
          photo: _photo(item['photo']),
          videoRate: video ? asIntOrNull(item['coins_per_minute_video']) : null,
          audioRate: video ? null : asIntOrNull(item['coins_per_minute_audio']),
          videoAvailable: video,
          audioAvailable: !video,
        );
      })
      .where((profile) => profile.profileKey.isNotEmpty)
      .toList(growable: false);

  /// [first] with the gaps filled from [other] (same host in both lists).
  static CallableProfile merge(CallableProfile first, CallableProfile other) =>
      CallableProfile(
        profileKey: first.profileKey,
        name: first.name,
        age: first.age ?? other.age,
        photo: first.photo ?? other.photo,
        videoRate: first.videoRate ?? other.videoRate,
        audioRate: first.audioRate ?? other.audioRate,
        videoAvailable: first.videoAvailable || other.videoAvailable,
        audioAvailable: first.audioAvailable || other.audioAvailable,
      );
}
