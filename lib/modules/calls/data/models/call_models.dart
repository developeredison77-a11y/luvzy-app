import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/call_config.dart';
import '../../domain/entities/call_gift.dart';
import '../../domain/entities/call_record.dart';
import '../../domain/entities/gift_catalog_item.dart';
import '../../domain/entities/random_match.dart';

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

  /// `POST /calls/random-match`. [type] is the type that was asked for (the
  /// answer repeats it, but the request decides).
  static RandomMatch randomMatch(Map<String, Object?> json, CallType type) {
    final data = asMap(json['data']);
    final match = asMap(data['match']);
    final orbit = [
      for (final item in asList(data['orbit']))
        if (_photo(asMap(item)['photo']) case final photo?) photo,
    ];
    return RandomMatch(
      type: type,
      host: RandomMatchHost(
        profileKey: asString(match['profile_key']),
        matchToken: asString(match['match_token']),
        name: asString(match['name']),
        age: asIntOrNull(match['age']),
        photoUrl: _photo(match['photo']),
        online: asStringOrNull(match['presence']) == 'online',
        paidHost: asBool(match['is_paid_host']),
        billable: asBool(match['billable']),
        coinsPerMinute: asInt(match['coins_per_minute']),
        userId: asIntOrNull(match['user_id']),
      ),
      orbitPhotos: orbit,
      balance: asIntOrNull(data['balance']),
    );
  }

  static String? _photo(Object? value) {
    final photo = asStringOrNull(value);
    return photo == null ? null : ApiSupport.resolveMediaUrl(photo);
  }

  static CallOptions? _callOptions(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    return CallOptions(
      audio: asBool(map['audio']),
      video: asBool(map['video']),
    );
  }

  static CallPeer peer(Object? json) {
    final map = asMap(json);
    return CallPeer(
      id: asInt(map['id']),
      name: asString(map['name']),
      age: asIntOrNull(map['age']),
      photo: _photo(map['photo']),
      role: asStringOrNull(map['role']),
      callOptions: _callOptions(map['call_options']),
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

  /// Name of a gift row that predates the catalog (the server sends none).
  static const _legacyGiftName = 'Coins gift';

  /// The gift fields the server repeats on requests, sent gifts and the
  /// newest-gift block: `gift_id`, `name`, `image_url`, `coins`.
  static CallGiftInfo giftInfo(Map<String, Object?> map) {
    final name = asStringOrNull(map['name']);
    return CallGiftInfo(
      giftId: asIntOrNull(map['gift_id']),
      name: name == null || name.trim().isEmpty ? _legacyGiftName : name,
      coins: asInt(map['coins']),
      imageUrl: _giftImage(map['image_url']),
    );
  }

  /// Gift pictures are public absolute URLs: kept as sent, no re-rooting.
  static String? _giftImage(Object? value) {
    final url = asStringOrNull(value);
    return url == null || url.isEmpty ? null : url;
  }

  static GiftCatalogItem? giftCatalogItem(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    final id = asIntOrNull(map['id']);
    if (id == null) return null;
    return GiftCatalogItem(
      id: id,
      code: asString(map['code']),
      name: asString(map['name']),
      coinPrice: asInt(map['coin_price']),
      imageUrl: _giftImage(map['image_url']),
    );
  }

  /// `{data: {gifts: [...], reserve_coins}}`.
  static List<GiftCatalogItem> giftCatalog(Map<String, Object?> response) =>
      asList(asMap(response['data'])['gifts'])
          .map(giftCatalogItem)
          .whereType<GiftCatalogItem>()
          .toList(growable: false);

  static CallGiftEvent? giftEvent(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    final id = asIntOrNull(map['id']);
    if (id == null) return null;
    return CallGiftEvent(
      id: id,
      gift: giftInfo(map),
      fromRequest: asBool(map['from_request']),
      createdAt: asDate(map['created_at']),
    );
  }

  static CallGiftRequest? giftRequest(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    final id = asIntOrNull(map['id']);
    if (id == null) return null;
    return CallGiftRequest(
      id: id,
      gift: giftInfo(map),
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
      maxSendable: asInt(map['max_sendable']),
      reserveCoins: asInt(map['reserve_coins']),
      cooldownUntil: asDate(map['cooldown_until']),
      limit: switch (asStringOrNull(map['limit'])) {
        'balance' => CallGiftLimit.balance,
        'call_cap' => CallGiftLimit.callCap,
        'paused' => CallGiftLimit.paused,
        _ => null,
      },
      callGiftsRemaining: asIntOrNull(map['call_gifts_remaining']),
      callGiftLimit: asIntOrNull(map['call_gift_limit']),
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
      latest: giftEvent(map['latest']),
    );
  }

  static CallRating? rating(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    return CallRating(
      canRate: asBool(map['can_rate']),
      stars: asIntOrNull(map['stars']),
      skipped: asBool(map['skipped']),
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
      answeredAtMs: asIntOrNull(map['answered_at_ms']),
      serverTimeMs: asIntOrNull(map['server_time_ms']),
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
      rating: rating(map['rating']),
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
}
