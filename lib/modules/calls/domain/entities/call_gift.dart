import 'package:equatable/equatable.dart';

/// A pending gift request from the callee, as the server reports it.
class CallGiftRequest extends Equatable {
  const CallGiftRequest({
    required this.id,
    required this.coins,
    required this.mine,
    this.expiresAt,
    this.expiresInSeconds,
  });

  final int id;
  final int coins;

  /// True when the signed-in member made the request (the callee).
  final bool mine;
  final DateTime? expiresAt;
  final int? expiresInSeconds;

  @override
  List<Object?> get props => [id, coins, mine, expiresAt, expiresInSeconds];
}

/// The constraint that sets the caller's `maxSendable`, as the server names
/// it. Null on [CallGiftOptions.limit] means an older server.
enum CallGiftLimit { balance, dailyCap, pairCap, paused }

/// The default `manual_max` (overall gift maximum), and the value used when
/// the server sends none.
const int callGiftDefaultManualMax = 1000;

/// The smallest `manual_max` the client accepts.
const int callGiftMinManualMax = 50;

/// What the signed-in member may do with gifts right now. The caller side
/// fills [canSend], [minCoins], [maxSendable] and [reserveCoins]; the callee
/// side fills [canRequest], [minCoins], [maxCoins] and [cooldownUntil]. The
/// server owns every limit.
class CallGiftOptions extends Equatable {
  const CallGiftOptions({
    this.canSend = false,
    this.canRequest = false,
    this.minCoins = 0,
    this.maxSendable = 0,
    this.reserveCoins = 0,
    this.maxCoins = 0,
    this.manualMax = callGiftDefaultManualMax,
    this.packages = const [],
    this.cooldownUntil,
    this.limit,
    this.dailyRemaining,
    this.pairRemaining,
    this.resetsAt,
  });

  final bool canSend;
  final bool canRequest;
  final int minCoins;

  /// Caller only: the most coins that can be sent now (0 when none).
  final int maxSendable;

  /// Caller only: coins that always stay on the balance.
  final int reserveCoins;

  /// Callee only: the largest amount she may ask for.
  final int maxCoins;

  /// The admin-set maximum for every gift amount, sent or requested, typed or
  /// picked from [packages].
  final int manualMax;
  final List<int> packages;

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
    minCoins,
    maxSendable,
    reserveCoins,
    maxCoins,
    manualMax,
    packages,
    cooldownUntil,
    limit,
    dailyRemaining,
    pairRemaining,
    resetsAt,
  ];
}

/// Gift totals of one call. The caller sees [coinsSent]; the callee sees
/// [coinsReceived] and her earnings from gifts.
class CallGiftSummary extends Equatable {
  const CallGiftSummary({
    this.coinsSent = 0,
    this.coinsReceived = 0,
    this.earningsPaise,
    this.earningsAmount,
  });

  final int coinsSent;
  final int coinsReceived;
  final int? earningsPaise;

  /// Rupee amount as formatted by the server.
  final String? earningsAmount;

  @override
  List<Object?> get props => [
    coinsSent,
    coinsReceived,
    earningsPaise,
    earningsAmount,
  ];
}
