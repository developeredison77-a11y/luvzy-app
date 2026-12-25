import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';
import 'call_gift.dart';

enum CallType { audio, video }

enum CallStatus {
  ringing,
  ongoing,
  ended,
  rejected,
  missed,
  cancelled,
  failed;

  /// The status the backend sent; unknown values read as [failed].
  static CallStatus parse(Object? value) => CallStatus.values.firstWhere(
    (status) => status.name == value,
    orElse: () => CallStatus.failed,
  );

  bool get isTerminal => this != ringing && this != ongoing;
}

/// Which call types a boy may start again with this member, as the server
/// reports them on history rows.
class CallOptions extends Equatable {
  const CallOptions({required this.audio, required this.video});

  final bool audio;
  final bool video;

  bool allows(CallType type) => type == CallType.video ? video : audio;

  @override
  List<Object?> get props => [audio, video];
}

/// The other member on a call.
class CallPeer extends Equatable {
  const CallPeer({
    required this.id,
    required this.name,
    this.age,
    this.photo,
    this.role,
    this.callOptions,
  });

  final int id;

  /// Empty when the server sent no name; pages show a fallback then.
  final String name;
  final int? age;
  final String? photo;
  final String? role;

  /// Null unless the viewer is a boy looking at a girl on a history row.
  final CallOptions? callOptions;

  @override
  List<Object?> get props => [id, name, age, photo, role, callOptions];
}

/// What the server reports about the caller's coins for a running call.
/// The client never computes charges; it only shows these values.
class CallBilling extends Equatable {
  const CallBilling({
    required this.balance,
    this.fundedUntil,
    this.secondsRemaining,
    this.lowBalance = false,
    this.talkSecondsRemaining,
    this.disconnectAt,
  });

  final int balance;
  final DateTime? fundedUntil;

  /// Seconds of paid time left (rounded up by the server).
  final int? secondsRemaining;

  /// The balance cannot pay the next minute.
  final bool lowBalance;

  /// Whole talk time the balance still covers, in seconds. Null when the
  /// server does not report it (older servers, non-billable calls).
  final int? talkSecondsRemaining;

  /// When the server will disconnect the call if no coins are added.
  final DateTime? disconnectAt;

  @override
  List<Object?> get props => [
    balance,
    fundedUntil,
    secondsRemaining,
    lowBalance,
    talkSecondsRemaining,
    disconnectAt,
  ];
}

/// What the server says about the caller's rating of a finished call. Only
/// callers (boys) get one; for the receiving host the call carries none.
class CallRating extends Equatable {
  const CallRating({this.canRate = false, this.stars, this.skipped = false});

  /// The call is finished, was answered and is still open for a rating.
  final bool canRate;

  /// The stars already given (1-5), when rated.
  final int? stars;

  /// The caller chose to skip the rating.
  final bool skipped;

  @override
  List<Object?> get props => [canRate, stars, skipped];
}

/// One call as the server describes it.
class CallRecord extends Equatable {
  const CallRecord({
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
    this.answeredAtMs,
    this.serverTimeMs,
    this.endedAt,
    this.endReason,
    this.billing,
    this.earningsAmount,
    this.earningsTotalAmount,
    this.gifts,
    this.giftOptions,
    this.giftRequest,
    this.rating,
  });

  final int id;
  final CallType type;
  final String? mode;
  final CallStatus status;

  /// `incoming` or `outgoing`, from the signed-in member's side.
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

  /// Answer time and server clock, epoch milliseconds (server clock). Both
  /// are null from an older backend; the call timer then counts locally.
  final int? answeredAtMs;
  final int? serverTimeMs;
  final DateTime? endedAt;

  /// The server's machine-readable reason, for example `insufficient_balance`.
  final String? endReason;
  final CallBilling? billing;

  /// Rupee amount (as formatted by the server) earned by a receiving paid host.
  final String? earningsAmount;

  /// Rupee amount of call minutes plus gifts; null on older servers.
  final String? earningsTotalAmount;

  /// Gift totals; null when the server sends none.
  final CallGiftSummary? gifts;
  final CallGiftOptions? giftOptions;

  /// The pending gift request, if any.
  final CallGiftRequest? giftRequest;

  /// The caller's rating state; null for the receiving host and for servers
  /// that send none.
  final CallRating? rating;

  bool get isIncoming => direction == 'incoming';
  bool get isVideo => type == CallType.video;

  @override
  List<Object?> get props => [
    id,
    type,
    mode,
    status,
    direction,
    peer,
    rateCoinsPerMinute,
    isBillable,
    billedMinutes,
    coinsCharged,
    durationSeconds,
    createdAt,
    ringExpiresAt,
    answeredAt,
    answeredAtMs,
    serverTimeMs,
    endedAt,
    endReason,
    billing,
    earningsAmount,
    earningsTotalAmount,
    gifts,
    giftOptions,
    giftRequest,
    rating,
  ];
}

/// Agora channel access for one call, issued by the server.
class RtcCredentials extends Equatable {
  const RtcCredentials({
    required this.appId,
    required this.channel,
    required this.uid,
    required this.token,
    this.expiresAt,
  });

  final String appId;
  final String channel;
  final int uid;
  final String token;

  /// When [token] stops working; null when the server did not say.
  final DateTime? expiresAt;

  /// False when the server sent no credentials, as for a paid call that is
  /// still ringing: the caller may join only after the callee accepts.
  bool get isUsable =>
      appId.isNotEmpty && channel.isNotEmpty && token.isNotEmpty;

  @override
  List<Object?> get props => [appId, channel, uid, token, expiresAt];
}

/// A call the member is part of, with the credentials to join it.
class CallSession extends Equatable {
  const CallSession({required this.call, required this.rtc});

  final CallRecord call;
  final RtcCredentials rtc;

  @override
  List<Object?> get props => [call, rtc];
}

/// One page of the member's call history.
class CallsPage extends Equatable implements Paged<CallRecord> {
  const CallsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
  });

  @override
  final List<CallRecord> items;
  @override
  final int currentPage;
  @override
  final int lastPage;

  /// The history endpoint does not report a total.
  @override
  int? get total => null;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [items, currentPage, lastPage];
}
