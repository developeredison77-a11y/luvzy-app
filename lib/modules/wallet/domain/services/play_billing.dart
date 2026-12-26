import 'package:equatable/equatable.dart';

/// Google Play `BillingClient.BillingResponseCode` values the app reacts to.
abstract final class PlayResponseCode {
  static const ok = 0;
  static const userCanceled = 1;
  static const serviceUnavailable = 2;
  static const billingUnavailable = 3;
  static const itemUnavailable = 4;
  static const developerError = 5;
  static const error = 6;
  static const itemAlreadyOwned = 7;
  static const itemNotOwned = 8;
  static const networkError = 12;
}

/// A Play in-app product with its localized price (from `queryProducts`).
class PlayProduct extends Equatable {
  const PlayProduct({
    required this.productId,
    required this.formattedPrice,
    required this.priceMicros,
    required this.currencyCode,
  });

  final String productId;
  final String formattedPrice;
  final int priceMicros;
  final String currencyCode;

  @override
  List<Object?> get props => [
    productId,
    formattedPrice,
    priceMicros,
    currencyCode,
  ];
}

enum PlayPurchaseState {
  purchased,
  pending,

  /// Unspecified or a state this app version does not know.
  unspecified,
}

/// A Play purchase as the native layer reports it. [purchaseToken] is a
/// secret: it must never be logged, so [toString] hides it.
class PlayPurchase extends Equatable {
  const PlayPurchase({
    required this.purchaseToken,
    required this.productIds,
    required this.purchaseState,
    this.orderId,
    this.isAcknowledged = false,
    this.obfuscatedAccountId,
    this.obfuscatedProfileId,
  });

  final String purchaseToken;
  final List<String> productIds;
  final PlayPurchaseState purchaseState;

  /// Google order id; absent for some test purchases.
  final String? orderId;
  final bool isAcknowledged;
  final String? obfuscatedAccountId;
  final String? obfuscatedProfileId;

  /// The product to verify (Play reports one per purchase for these packs).
  String get productId => productIds.isEmpty ? '' : productIds.first;

  @override
  List<Object?> get props => [
    purchaseToken,
    productIds,
    purchaseState,
    orderId,
    isAcknowledged,
    obfuscatedAccountId,
    obfuscatedProfileId,
  ];

  @override
  String toString() =>
      'PlayPurchase(productIds: $productIds, state: $purchaseState)';
}

/// Result of opening the Play purchase sheet. Only [responseCode] is known;
/// the purchase itself arrives later as a [PlayPurchasesUpdated] event.
class PlayLaunchResult extends Equatable {
  const PlayLaunchResult(this.responseCode);

  final int responseCode;

  bool get isOk => responseCode == PlayResponseCode.ok;
  bool get isUserCanceled => responseCode == PlayResponseCode.userCanceled;
  bool get isAlreadyOwned => responseCode == PlayResponseCode.itemAlreadyOwned;

  @override
  List<Object?> get props => [responseCode];
}

sealed class PlayBillingEvent {
  const PlayBillingEvent();
}

/// `PurchasesUpdatedListener` result: [purchases] is empty unless
/// [responseCode] is [PlayResponseCode.ok].
class PlayPurchasesUpdated extends PlayBillingEvent with EquatableMixin {
  const PlayPurchasesUpdated({
    required this.responseCode,
    required this.purchases,
  });

  final int responseCode;
  final List<PlayPurchase> purchases;

  @override
  List<Object?> get props => [responseCode, purchases];
}

/// The user picked the developer's own billing in the user choice dialog.
/// [externalTransactionToken] is a secret: [toString] hides it.
class PlayUserChoiceSelected extends PlayBillingEvent with EquatableMixin {
  const PlayUserChoiceSelected({
    required this.externalTransactionToken,
    required this.productIds,
  });

  final String externalTransactionToken;
  final List<String> productIds;

  @override
  List<Object?> get props => [externalTransactionToken, productIds];

  @override
  String toString() => 'PlayUserChoiceSelected(productIds: $productIds)';
}

/// The native layer refused a call (`not_connected`, `query_failed`, a
/// platform error). Carries no purchase data.
class PlayBillingException implements Exception {
  const PlayBillingException(this.code, {this.responseCode, this.message});

  final String code;

  /// Play `BillingResponseCode` when the native layer reported one.
  final int? responseCode;
  final String? message;

  bool get isNotConnected => code == 'not_connected';

  @override
  String toString() =>
      'PlayBillingException($code, responseCode: $responseCode)';
}

/// Seam over the native Play Billing channel. No purchase is ever consumed
/// by the app: the server verifies, credits and consumes.
abstract interface class PlayBilling {
  /// Connects the billing client; [userChoice] enables the user choice
  /// billing dialog (India).
  Future<void> connect({bool userChoice = false});

  Future<List<PlayProduct>> queryProducts(List<String> productIds);

  Future<PlayLaunchResult> launch({
    required String productId,
    required String obfuscatedAccountId,
    required String obfuscatedProfileId,
  });

  /// Purchases Play still lists for this user (unconsumed / pending).
  Future<List<PlayPurchase>> queryPurchases();

  /// Purchase updates and user choice selections. The native side keeps a
  /// short backlog, so a late listener still gets earlier events.
  Stream<PlayBillingEvent> get events;

  Future<void> endConnection();
}
