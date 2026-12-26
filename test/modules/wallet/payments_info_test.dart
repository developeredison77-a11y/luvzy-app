import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/payments_info.dart';

void main() {
  const play = PaymentsInfo(enabled: false, playBillingEnabled: true);

  test('Play sells on Android without the Razorpay lock', () {
    expect(
      play.canPurchase(checkoutEnabled: false, clientPlatform: 'android'),
      isTrue,
    );
    expect(
      play.canPurchase(checkoutEnabled: false, clientPlatform: 'ios'),
      isFalse,
    );
  });

  test('a build that never buys through Play cannot buy through it', () {
    expect(
      play.canPurchase(
        checkoutEnabled: false,
        clientPlatform: 'android',
        playSupported: false,
      ),
      isFalse,
    );
    expect(
      const PaymentsInfo(enabled: true).canPurchase(
        checkoutEnabled: true,
        clientPlatform: 'android',
        playSupported: false,
      ),
      isTrue,
    );
  });
}
