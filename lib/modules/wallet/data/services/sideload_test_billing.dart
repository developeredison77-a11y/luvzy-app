import 'package:flutter/foundation.dart' show kDebugMode;

import '../../../../core/config/app_env.dart';
import '../../domain/entities/coin_package.dart';
import '../../domain/entities/play_order.dart';
import '../../domain/services/alternative_billing.dart';
import 'unavailable_alternative_billing.dart';

/// Sideloaded debug builds (`LUVZY_SIDELOAD_TEST_BILLING=true`): skips the Play
/// choice flow so no external transaction token is sent. The server accepts
/// this only in Razorpay test mode outside production; otherwise it answers
/// 403 and the purchase stays unavailable.
class SideloadTestBilling implements AlternativeBillingChoice {
  const SideloadTestBilling();

  @override
  Future<AlternativeBillingResult> chooseBilling(
    CoinPackage pack, {
    PlayOrder? playOrder,
  }) async => const AlternativeBillingNotRequired();
}

/// The billing choice the wallet module binds. Test-only path: never in a
/// release or profile build (debug only), both `.env` locks must be on, and the server still decides
/// (local/testing only). Otherwise the default, unavailable choice.
AlternativeBillingChoice alternativeBillingFor(
  AppEnv env, {
  bool releaseMode = !kDebugMode,
}) => !releaseMode && env.razorpayCheckoutEnabled && env.sideloadTestBilling
    ? const SideloadTestBilling()
    : const UnavailableAlternativeBilling();
