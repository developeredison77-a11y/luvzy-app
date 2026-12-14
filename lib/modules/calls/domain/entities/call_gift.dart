import 'package:equatable/equatable.dart';

/// The gift a request, a sent gift or a notice is about, as the server froze
/// it when it happened (name, picture and coins do not follow later catalog
/// edits).
class CallGiftInfo extends Equatable {
  const CallGiftInfo({
    required this.name,
    required this.coins,
    this.giftId,
    this.imageUrl,
  });

  /// Null for a gift sent before the catalog existed.
  final int? giftId;
  final String name;
  final int coins;
  final String? imageUrl;

  @override
  List<Object?> get props => [giftId, name, coins, imageUrl];
}

/// A pending gift request from the callee, as the server reports it.
class CallGiftRequest extends Equatable {
  const CallGiftRequest({
    required this.id,
    required this.gift,
    required this.mine,
    this.expiresAt,
    this.expiresInSeconds,
  });

  final int id;
  final CallGiftInfo gift;

  /// True when the signed-in member made the request (the callee).
  final bool mine;
  final DateTime? expiresAt;
  final int? expiresInSeconds;

  int get coins => gift.coins;

  @override
  List<Object?> get props => [id, gift, mine, expiresAt, expiresInSeconds];
}

/// The newest gift of a call; a new [id] means a new gift arrived.
class CallGiftEvent extends Equatable {
  const CallGiftEvent({
    required this.id,
    required this.gift,
    this.fromRequest = false,
    this.createdAt,
  });

  final int id;
  final CallGiftInfo gift;
  final bool fromRequest;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [id, gift, fromRequest, createdAt];
}

/// The constraint that sets the caller's `maxSendable`, as the server names
/// it. Null on [CallGiftOptions.limit] means an older server.
enum CallGiftLimit { balance, dailyCap, pairCap, paused }

/// What the signed-in member may do with gifts right now. The caller side
/// fills [canSend], [maxSendable] and [reserveCoins]; the callee side fills
/// [canRequest] and [cooldownUntil]. The server owns every limit.
class CallGiftOptions extends Equatable {
  const CallGiftOptions({
    this.canSend = false,
    this.canRequest = false,
    this.maxSendable = 0,
    this.reserveCoins = 0,
    this.cooldownUntil,
    this.limit,
    this.dailyRemaining,
    this.pairRemaining,
    this.resetsAt,
  });

  final bool canSend;
  final bool canRequest;

  /// Caller only: the most coins one gift may cost now (0 when none).
  final int maxSendable;

  /// Caller only: coins that always stay on the balance.
  final int reserveCoins;

  /// Callee only: when she may ask again after a decline or expiry.
  final DateTime? cooldownUntil;

  /// Caller only: what sets [maxSendable]; null from older servers.
  final CallGiftLimit? limit;

  /// Caller only: coins left under the daily cap, and under the cap for this
  /// pair.
  final int? dailyRemaining;
  final int? pairRemaining;

  /// Caller only: when the daily caps reset.
  final DateTime? resetsAt;

  @override
  List<Object?> get props => [
    canSend,
    canRequest,
    maxSendable,
    reserveCoins,
    cooldownUntil,
    limit,
    dailyRemaining,
    pairRemaining,
    resetsAt,
  ];
}

/// Gift totals of one call. The caller sees [coinsSent]; the callee sees
/// [coinsReceived] and her earnings from gifts. [latest] is the newest gift.
class CallGiftSummary extends Equatable {
  const CallGiftSummary({
    this.coinsSent = 0,
    this.coinsReceived = 0,
    this.earningsPaise,
    this.earningsAmount,
    this.latest,
  });

  final int coinsSent;
  final int coinsReceived;
  final int? earningsPaise;

  /// Rupee amount as formatted by the server.
  final String? earningsAmount;
  final CallGiftEvent? latest;

  @override
  List<Object?> get props => [
    coinsSent,
    coinsReceived,
    earningsPaise,
    earningsAmount,
    latest,
  ];
}
