// Which AlternativeBillingChoice the wallet module binds (alternativeBillingFor).
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/modules/wallet/data/services/sideload_test_billing.dart';
import 'package:luvzy_app/modules/wallet/data/services/unavailable_alternative_billing.dart';

void main() {
  test('both locks on binds SideloadTestBilling', () {
    expect(
      alternativeBillingFor(
        const AppEnv(razorpayCheckoutEnabled: true, sideloadTestBilling: true),
      ),
      isA<SideloadTestBilling>(),
    );
  });

  test('either lock off binds UnavailableAlternativeBilling', () {
    for (final env in const [
      AppEnv(razorpayCheckoutEnabled: true),
      AppEnv(sideloadTestBilling: true),
      AppEnv(),
    ]) {
      expect(alternativeBillingFor(env), isA<UnavailableAlternativeBilling>());
    }
  });

  test('a release build never binds SideloadTestBilling', () {
    expect(
      alternativeBillingFor(
        const AppEnv(razorpayCheckoutEnabled: true, sideloadTestBilling: true),
        releaseMode: true,
      ),
      isA<UnavailableAlternativeBilling>(),
    );
  });
}
