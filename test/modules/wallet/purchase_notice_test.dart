import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_state.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/widgets/purchase_notice.dart';

void main() {
  test('a refused live purchase says this is a test version', () {
    final notice = purchaseNotice(
      appText,
      PurchaseFailed(
        PurchaseFailureReason.playRejected,
        failure: PlayPurchaseRejectedFailure(
          const Failure(
            FailureKind.validation,
            reason: 'live_purchase_refused',
          ),
        ),
      ),
    );

    expect(
      notice?.text,
      'This test version of LUVZY accepts only Google Play test purchases. '
      'No coins were added, and Google Play refunds this purchase '
      'automatically.',
    );
  });
}
