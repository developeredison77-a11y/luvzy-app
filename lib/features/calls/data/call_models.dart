import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';

enum CallType { audio, video }

enum CallStatus {
  ringing,
  ongoing,
  ended,
  rejected,
  missed,
  cancelled,
  failed;

  static CallStatus parse(Object? value) => CallStatus.values.firstWhere(
    (status) => status.name == value,
    orElse: () => CallStatus.failed,
  );

  bool get isTerminal => this != ringing && this != ongoing;
}

@immutable
class CallConfig {
  const CallConfig({
    required this.enabled,
    this.appId,
    this.ringTimeoutSeconds = 45,
    this.heartbeatIntervalSeconds = 15,
  });
  factory CallConfig.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return CallConfig(
      enabled: asBool(data['enabled']),
      appId: asStringOrNull(data['app_id']),
      ringTimeoutSeconds: asInt(data['ring_timeout_seconds'], 45),
      heartbeatIntervalSeconds: asInt(data['heartbeat_interval_seconds'], 15),
    );
  }
  final bool enabled;
  final String? appId;
  final int ringTimeoutSeconds;
  final int heartbeatIntervalSeconds;
}

@immutable
class CallPeer {
  const CallPeer({
    required this.id,
    required this.name,
    this.age,
    this.photo,
    this.role,
  });
  factory CallPeer.fromJson(
    Object? json, {
    String Function(String)? resolveUrl,
  }) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    return CallPeer(
      id: asInt(map['id']),
      name: asString(map['name'], 'LUVZY member'),
      age: asIntOrNull(map['age']),
      photo: photo == null || resolveUrl == null ? photo : resolveUrl(photo),
      role: asStringOrNull(map['role']),
    );
  }
  final int id;
  final String name;
  final int? age;
  final String? photo;
  final String? role;
}

@immutable
class CallBilling {
  const CallBilling({
    required this.balance,
    this.fundedUntil,
    this.secondsRemaining,
    this.lowBalance = false,
  });
  factory CallBilling.fromJson(Object? json) {
    final map = asMap(json);
    return CallBilling(
      balance: asInt(map['balance']),
      fundedUntil: asDate(map['funded_until']),
      secondsRemaining: asIntOrNull(map['seconds_remaining']),
      lowBalance: asBool(map['low_balance']),
    );
  }
  final int balance;
  final DateTime? fundedUntil;
  final int? secondsRemaining;
  final bool lowBalance;
}

@immutable
class CallPayload {
  const CallPayload({
    required this.id,
    required this.type,
    required this.status,
    required this.direction,
    required this.peer,
    required this.rateCoinsPerMinute,
    required this.isBillable,
    required this.billedMinutes,
    required this.coinsCharged,
    required this.durationSeconds,
    this.mode,
    this.createdAt,
    this.ringExpiresAt,
    this.answeredAt,
    this.endedAt,
    this.endReason,
    this.billing,
    this.earningsAmount,
  });

  factory CallPayload.fromJson(
    Object? json, {
    String Function(String)? resolveUrl,
  }) {
    final map = asMap(json);
    final earnings = map['earnings'];
    return CallPayload(
      id: asInt(map['id']),
      type: asString(map['type']) == 'audio' ? CallType.audio : CallType.video,
      mode: asStringOrNull(map['mode']),
      status: CallStatus.parse(map['status']),
      direction: asString(map['direction'], 'outgoing'),
      peer: CallPeer.fromJson(map['peer'], resolveUrl: resolveUrl),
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
      billing: map['billing'] is Map
          ? CallBilling.fromJson(map['billing'])
          : null,
      earningsAmount: earnings is Map
          ? asStringOrNull(asMap(earnings)['amount'])
          : null,
    );
  }

  final int id;
  final CallType type;
  final String? mode;
  final CallStatus status;
  final String direction;
  final CallPeer peer;
  final int rateCoinsPerMinute;
  final bool isBillable;
  final int billedMinutes;
  final int coinsCharged;
  final int durationSeconds;
  final DateTime? createdAt;
  final DateTime? ringExpiresAt;
  final DateTime? answeredAt;
  final DateTime? endedAt;
  final String? endReason;
  final CallBilling? billing;

  /// Rupee amount (as formatted by the server) earned by a receiving paid host.
  final String? earningsAmount;

  bool get isIncoming => direction == 'incoming';
  bool get isVideo => type == CallType.video;
}

@immutable
class RtcCredentials {
  const RtcCredentials({
    required this.appId,
    required this.channel,
    required this.uid,
    required this.token,
  });
  factory RtcCredentials.fromJson(Object? json) {
    final map = asMap(json);
    return RtcCredentials(
      appId: asString(map['app_id']),
      channel: asString(map['channel']),
      uid: asInt(map['uid']),
      token: asString(map['token']),
    );
  }
  final String appId;
  final String channel;
  final int uid;
  final String token;
}

@immutable
class CallSession {
  const CallSession({required this.call, required this.rtc});
  final CallPayload call;
  final RtcCredentials rtc;
}

@immutable
class CallsPage {
  const CallsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
  });
  final List<CallPayload> items;
  final int currentPage;
  final int lastPage;
  bool get hasMore => currentPage < lastPage;
}

/// A member who can currently be called, from the random-call profile list.
@immutable
class CallableProfile {
  const CallableProfile({
    required this.profileKey,
    required this.name,
    this.age,
    this.photo,
    this.videoRate,
    this.audioRate,
    this.videoAvailable = false,
    this.audioAvailable = false,
  });
  final String profileKey;
  final String name;
  final int? age;
  final String? photo;

  /// Coins per minute; null when the host takes calls for free.
  final int? videoRate;
  final int? audioRate;
  final bool videoAvailable;
  final bool audioAvailable;

  CallableProfile merge(CallableProfile other) => CallableProfile(
    profileKey: profileKey,
    name: name,
    age: age ?? other.age,
    photo: photo ?? other.photo,
    videoRate: videoRate ?? other.videoRate,
    audioRate: audioRate ?? other.audioRate,
    videoAvailable: videoAvailable || other.videoAvailable,
    audioAvailable: audioAvailable || other.audioAvailable,
  );
}

/// Who an outgoing call is placed to. Exactly one target is set.
@immutable
class CallTarget {
  const CallTarget.profile(this.profileKey) : calleeId = null, random = false;
  const CallTarget.callee(this.calleeId) : profileKey = null, random = false;
  const CallTarget.random() : profileKey = null, calleeId = null, random = true;
  final String? profileKey;
  final int? calleeId;
  final bool random;
}
