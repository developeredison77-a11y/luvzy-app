import 'package:equatable/equatable.dart';

import '../entities/play_order.dart';
import '../repositories/wallet_repository.dart';
import '../services/play_billing.dart';
import 'verify_play_purchase.dart';

/// What one recovery run did.
class PlayRecoverySummary extends Equatable {
  const PlayRecoverySummary({
    this.credited = 0,
    this.pending = 0,
    this.failed = 0,
    this.closed = 0,
    this.liveRefused = 0,
  });

  /// Purchases the server answered 200 for (an earlier credit counts too).
  final int credited;

  /// Purchases the server holds as pending (202).
  final int pending;

  /// Purchases the server could not be asked, or refused for another reason
  /// than [closed] and [liveRefused].
  final int failed;

  /// Purchases the server refused because their order is closed (`order_closed`,
  /// the order was refunded or replaced). Reported once per purchase.
  final int closed;

  /// Live purchases a test server refused (`live_purchase_refused`). Reported
  /// once per purchase.
  final int liveRefused;

  @override
  List<Object?> get props => [credited, pending, failed, closed, liveRefused];
}

/// Sends the Play purchases Play still lists for this member to the server
/// (an earlier unconsumed purchase, a pending UPI purchase that settled
/// later). The server is idempotent: it credits once, consumes the purchase
/// and answers 200 for a token it already credited.
///
/// Only purchases of this member are sent: a purchase must carry a LUVZY
/// profile id and the member's own [playAccountId]. Another account's
/// purchase on the same device is skipped (the server would raise a payment
/// alert for each such request). A purchase the server refused for good is
/// not sent again during this app run. Never throws for one bad purchase and
/// never logs a purchase token.
class RecoverPlayPurchases {
  RecoverPlayPurchases(
    this._play,
    this._verify, {
    required bool Function() userChoiceEnabled,
  }) : _userChoiceEnabled = userChoiceEnabled;

  final PlayBilling _play;
  final VerifyPlayPurchase _verify;

  /// Connects with the same user choice setting as the purchase flow, so a
  /// recovery never rebuilds the billing client the flow depends on.
  final bool Function() _userChoiceEnabled;

  static final _profileId = RegExp(r'^lvz_cp_\d+$');

  /// Tokens the server refused for good: never sent again in this app run.
  final _closedTokens = <String>{};

  /// [isCurrent] turns false when the session changed (sign out, another
  /// member): the run stops before its next request.
  Future<PlayRecoverySummary> call({
    required String? playAccountId,
    bool Function()? isCurrent,
  }) async {
    if (playAccountId == null || playAccountId.isEmpty) {
      return const PlayRecoverySummary();
    }
    bool current() => isCurrent?.call() ?? true;
    final List<PlayPurchase> purchases;
    try {
      await _play.connect(userChoice: _userChoiceEnabled());
      purchases = await _play.queryPurchases();
    } on Exception {
      return const PlayRecoverySummary(failed: 1);
    }
    var credited = 0;
    var pending = 0;
    var failed = 0;
    var closed = 0;
    var liveRefused = 0;
    final seen = <String>{};
    for (final purchase in purchases) {
      if (!current()) break;
      if (purchase.purchaseState == PlayPurchaseState.unspecified ||
          !_isMine(purchase, playAccountId) ||
          purchase.productId.isEmpty ||
          _closedTokens.contains(purchase.purchaseToken) ||
          !seen.add(purchase.purchaseToken)) {
        continue;
      }
      try {
        final PlayVerifyResult result = await _verify(
          purchaseToken: purchase.purchaseToken,
          productId: purchase.productId,
        );
        if (result.pending) {
          pending++;
        } else {
          credited++;
        }
      } on PlayPurchaseRejectedFailure catch (failure) {
        switch (failure.rejection) {
          case PlayPurchaseRejection.orderClosed:
            _closedTokens.add(purchase.purchaseToken);
            closed++;
          case PlayPurchaseRejection.livePurchaseRefused:
            _closedTokens.add(purchase.purchaseToken);
            liveRefused++;
          default:
            failed++;
        }
      } on Exception {
        failed++;
      }
    }
    return PlayRecoverySummary(
      credited: credited,
      pending: pending,
      failed: failed,
      closed: closed,
      liveRefused: liveRefused,
    );
  }

  bool _isMine(PlayPurchase purchase, String playAccountId) {
    final profile = purchase.obfuscatedProfileId;
    return profile != null &&
        _profileId.hasMatch(profile) &&
        purchase.obfuscatedAccountId == playAccountId;
  }
}
