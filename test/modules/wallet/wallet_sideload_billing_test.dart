// Sideloaded test billing (LUVZY_SIDELOAD_TEST_BILLING): no Play token is
// sent; the normal Android path still needs the billing choice.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/modules/wallet/data/services/sideload_test_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_event.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../fakes/wallet/wallet_kit.dart';

void main() {
  late PurchaseRig rig;
  late FakeHttpAdapter adapter;

  setUp(() {
    final kit = ModuleTestKit();
    adapter = kit.adapter
      ..reply('POST', '/wallet/orders', 201, {
        'data': {'order': orderJson('created'), 'checkout': checkoutJson},
      });
    rig = PurchaseRig(kit);
  });
  tearDown(() => rig.dispose());

  Future<void> startAndroid() async {
    final ready = rig.bloc.stream.firstWhere(
      (s) =>
          s is PurchaseInProgress && s.phase == PurchasePhase.awaitingCheckout,
    );
    rig.bloc.add(PurchaseRequested(starterPack, platform: 'android'));
    await ready;
  }

  test('AppEnv: only the literal true enables sideload test billing', () {
    expect(AppEnv.fromMap(const {}).sideloadTestBilling, isFalse);
    expect(
      AppEnv.fromMap(const {
        'LUVZY_SIDELOAD_TEST_BILLING': 'TRUE',
      }).sideloadTestBilling,
      isFalse,
    );
    expect(
      AppEnv.fromMap(const {
        'LUVZY_SIDELOAD_TEST_BILLING': 'true',
      }).sideloadTestBilling,
      isTrue,
    );
  });

  test('SideloadTestBilling answers not required', () async {
    expect(
      await const SideloadTestBilling().chooseBilling(starterPack),
      isA<AlternativeBillingNotRequired>(),
    );
  });

  test(
    'not required: order is created without a token and Checkout opens',
    () async {
      rig.billing.result = const AlternativeBillingNotRequired();
      await startAndroid();
      final body = adapter.sent('POST', '/wallet/orders').single.json;
      expect(body.containsKey('external_transaction_token'), isFalse);
      expect(body['package_id'], starterPack.id);
      expect(rig.gateway.opened, hasLength(1));
    },
  );

  test('normal android path still sends the Play token', () async {
    await startAndroid();
    final body = adapter.sent('POST', '/wallet/orders').single.json;
    expect(body['external_transaction_token'], 'ext-token-1');
  });

  test(
    'a second tap while an order is in progress creates no second order',
    () async {
      rig.bloc.add(PurchaseRequested(starterPack, platform: 'android'));
      rig.bloc.add(PurchaseRequested(starterPack, platform: 'android'));
      await rig.bloc.stream.firstWhere(
        (s) =>
            s is PurchaseInProgress &&
            s.phase == PurchasePhase.awaitingCheckout,
      );
      await Future<void>.delayed(Duration.zero);
      expect(adapter.sent('POST', '/wallet/orders'), hasLength(1));
      expect(rig.gateway.opened, hasLength(1));
    },
  );
}
