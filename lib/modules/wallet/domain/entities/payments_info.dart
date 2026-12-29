import 'package:equatable/equatable.dart';

/// Whether the server lets this app sell coins, and how
/// (`data.payments` of `GET /wallet`).
class PaymentsInfo extends Equatable {
  const PaymentsInfo({
    required this.enabled,
    this.provider,
    this.mode,
    this.platform,
    this.unavailableReason,
    this.playBillingEnabled = false,
    this.alternativeBilling = false,
    this.playAccountId,
  });

  final bool enabled;
  final String? provider;
  final String? mode;

  /// `website`, `android` or `ios` as the server saw the request, if sent.
  final String? platform;

  /// `disabled`, `not_configured`, `platform_disabled`,
  /// `billing_not_enrolled` or null.
  final String? unavailableReason;

  /// `payments.play_billing.enabled`: the server sells coins through Google
  /// Play Billing. False when the server did not say.
  final bool playBillingEnabled;

  /// `payments.play_billing.alternative_billing`: Razorpay may be offered
  /// next to Play (user choice billing). False when absent.
  final bool alternativeBilling;

  /// `payments.play_billing.obfuscated_account_id`: this member's Play
  /// account id. Only Play purchases that carry it belong to this member.
  /// Null while Play billing is off or the server did not send it.
  final String? playAccountId;

  bool get isTestMode => mode == 'test';

  /// Whether a purchase from this app goes through Google Play.
  /// [clientPlatform] stands in when the server did not say its platform.
  bool usesPlay({required String clientPlatform, bool playSupported = true}) =>
      isPlayPurchase(
        platform: platform ?? clientPlatform,
        playSupported: playSupported,
        playBilling: playBillingEnabled,
      );

  /// Whether this app may buy coins: through Google Play on Android when the
  /// server sells through Play (the build's Razorpay lock does not apply to
  /// it), or through Razorpay when the build allows it and the server too.
  /// [clientPlatform] stands in when the server did not say its platform.
  /// A build that never buys through Play (a sideloaded Razorpay test build)
  /// passes `playSupported: false`.
  bool canPurchase({
    required bool checkoutEnabled,
    required String clientPlatform,
    bool playSupported = true,
  }) =>
      usesPlay(clientPlatform: clientPlatform, playSupported: playSupported) ||
      (checkoutEnabled && enabled);

  /// True when the server withholds purchases for this app platform.
  bool get isPlatformBlocked => isPlatformBlockedReason(unavailableReason);

  @override
  List<Object?> get props => [
    enabled,
    provider,
    mode,
    platform,
    unavailableReason,
    playBillingEnabled,
    alternativeBilling,
    playAccountId,
  ];
}

/// The one rule for "this purchase goes through Google Play": Android, a
/// build that may buy through Play, and a server that sells through it.
bool isPlayPurchase({
  required String platform,
  required bool playSupported,
  required bool playBilling,
}) => platform == 'android' && playSupported && playBilling;

/// Reasons for which the app shows the neutral "not available in the app
/// yet" copy rather than a generic outage message.
bool isPlatformBlockedReason(String? reason) =>
    reason == 'platform_disabled' || reason == 'billing_not_enrolled';
