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
  });

  final bool enabled;
  final String? provider;
  final String? mode;

  /// `website`, `android` or `ios` as the server saw the request, if sent.
  final String? platform;

  /// `disabled`, `not_configured`, `platform_disabled`,
  /// `billing_not_enrolled` or null.
  final String? unavailableReason;

  bool get isTestMode => mode == 'test';

  /// True when the server withholds purchases for this app platform.
  bool get isPlatformBlocked => isPlatformBlockedReason(unavailableReason);

  @override
  List<Object?> get props => [
    enabled,
    provider,
    mode,
    platform,
    unavailableReason,
  ];
}

/// Reasons for which the app shows the neutral "not available in the app
/// yet" copy rather than a generic outage message.
bool isPlatformBlockedReason(String? reason) =>
    reason == 'platform_disabled' || reason == 'billing_not_enrolled';
