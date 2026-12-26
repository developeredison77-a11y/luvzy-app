import '../entities/coin_package.dart';
import '../entities/play_order.dart';
import 'play_billing.dart';

/// Outcome of asking the user which billing system to use for a coin pack
/// (Google Play user choice billing).
sealed class AlternativeBillingResult {
  const AlternativeBillingResult();
}

/// The user picked Google Play Billing and Play returned [purchase]
/// (purchased or pending). The server verifies it.
class PlayBillingChosen extends AlternativeBillingResult {
  const PlayBillingChosen(this.purchase);

  final PlayPurchase purchase;
}

/// The user picked the developer's own billing. [externalTransactionToken]
/// is the Play-issued token the server must report to Google for this sale.
class AlternativeBillingChosen extends AlternativeBillingResult {
  const AlternativeBillingChosen(this.externalTransactionToken);

  final String externalTransactionToken;
}

/// Sideloaded test build: no Play choice and no external transaction token;
/// the server accepts the order only in Razorpay test mode outside production.
class AlternativeBillingNotRequired extends AlternativeBillingResult {
  const AlternativeBillingNotRequired();
}

/// The choice flow cannot run (not enrolled, plugin missing, error).
class AlternativeBillingUnavailable extends AlternativeBillingResult {
  const AlternativeBillingUnavailable();
}

/// The user closed the Play purchase sheet without buying. Still an
/// [AlternativeBillingUnavailable] for callers that do not tell the two apart
/// (no purchase starts); the purchase flow may use it to stay silent.
class AlternativeBillingCancelled extends AlternativeBillingUnavailable {
  const AlternativeBillingCancelled();
}

/// Why Play may already hold a purchase the app has not seen.
enum PlayRecoveryReason {
  /// Play answered `ITEM_ALREADY_OWNED`: an earlier, unconsumed purchase.
  alreadyOwned,

  /// No outcome arrived in time; the user may still complete the payment.
  timedOut,
}

/// The Play sheet gave no usable outcome, but Play may hold a purchase for
/// this user: the caller should list `PlayBilling.queryPurchases()` and send
/// any matching purchase to the server (recovery) instead of starting a new
/// one. Extends [AlternativeBillingUnavailable] so a caller that does not
/// know it treats it as "cannot start".
class AlternativeBillingNeedsRecovery extends AlternativeBillingUnavailable {
  const AlternativeBillingNeedsRecovery(this.reason);

  final PlayRecoveryReason reason;
}

/// Seam for Google Play user choice billing (India). No plugin is wired
/// yet; the default implementation is unavailable, so no purchase starts.
///
/// TODO(billing): replace `UnavailableAlternativeBilling` with a real
/// implementation. Blockers: Play user choice billing enrolment for India
/// must be approved, Play Billing products for the coin packs must exist,
/// and the server must report external transactions to Google.
abstract interface class AlternativeBillingChoice {
  /// [playOrder] is the server's Play order for [pack] (its obfuscated ids
  /// go into the Play purchase); implementations that do not sell through
  /// Play ignore it.
  Future<AlternativeBillingResult> chooseBilling(
    CoinPackage pack, {
    PlayOrder? playOrder,
  });
}
