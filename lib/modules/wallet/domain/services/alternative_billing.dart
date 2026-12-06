import '../entities/coin_package.dart';

/// Outcome of asking the user which billing system to use for a coin pack
/// (Google Play user choice billing).
sealed class AlternativeBillingResult {
  const AlternativeBillingResult();
}

/// The user picked Google Play Billing.
class PlayBillingChosen extends AlternativeBillingResult {
  const PlayBillingChosen();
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

/// Seam for Google Play user choice billing (India). No plugin is wired
/// yet; the default implementation is unavailable, so no purchase starts.
///
/// TODO(billing): replace `UnavailableAlternativeBilling` with a real
/// implementation. Blockers: Play user choice billing enrolment for India
/// must be approved, Play Billing products for the coin packs must exist,
/// and the server must report external transactions to Google.
abstract interface class AlternativeBillingChoice {
  Future<AlternativeBillingResult> chooseBilling(CoinPackage pack);
}
