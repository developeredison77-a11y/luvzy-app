import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/models/wallet_models.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_package.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';
import 'package:luvzy_app/modules/wallet/domain/services/alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/razorpay_gateway.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/create_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/report_coin_order_failure.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_coin_order.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_event.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_state.dart';

import '../../fakes/support/module_test_kit.dart';

class _UnusedRepository implements WalletRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected wallet request: ${invocation.memberName}');
}

class _Gateway implements RazorpayGateway {
  final controller = StreamController<RazorpayEvent>.broadcast();
  int opened = 0;
  @override
  Stream<RazorpayEvent> get events => controller.stream;
  @override
  void open(Map<String, Object?> options) => opened++;
  @override
  void dispose() => controller.close();
}

class _Billing implements AlternativeBillingChoice {
  int requests = 0;
  @override
  Future<AlternativeBillingResult> chooseBilling(
    CoinPackage pack, {
    PlayOrder? playOrder,
  }) async {
    requests++;
    return const AlternativeBillingUnavailable();
  }
}

void main() {
  test(
    'wallet and order requests retain paging and server response values',
    () async {
      final kit = ModuleTestKit();
      addTearDown(kit.dispose);
      kit.adapter.reply('GET', '/wallet', 200, {
        'data': {
          'balance': 73,
          'payments': {'enabled': false},
        },
      });
      kit.adapter.reply('GET', '/wallet/orders', 200, {'data': []});
      final remote = WalletRemoteDataSource(kit.api);
      final wallet = WalletSummaryModel.fromJson(await remote.wallet());
      expect(wallet.balance, 73);
      expect(wallet.payments.enabled, isFalse);
      await remote.orders(page: 3, perPage: 15);
      expect(
        kit.adapter.sent('GET', '/wallet/orders').single.uri.queryParameters,
        {'page': '3', 'per_page': '15'},
      );
    },
  );

  test(
    'disabled checkout sends no order and never opens provider or billing',
    () async {
      final gateway = _Gateway();
      final billing = _Billing();
      final repo = _UnusedRepository();
      final bloc = PurchaseBloc(
        checkoutEnabled: false,
        gateway: gateway,
        billing: billing,
        createOrder: CreateCoinOrder(repo),
        verifyOrder: VerifyCoinOrder(repo),
        reportFailure: ReportCoinOrderFailure(repo),
        getOrder: GetCoinOrder(repo),
      );
      addTearDown(bloc.close);
      const pack = CoinPackage(
        id: 7,
        code: 'test',
        name: 'Test',
        coins: 10,
        bonusCoins: 0,
        totalCoins: 10,
        priceMinor: 500,
        currency: 'INR',
      );
      final unavailable = bloc.stream.firstWhere(
        (s) => s is PurchaseUnavailable,
      );
      bloc.add(const PurchaseRequested(pack, platform: 'android'));
      expect(await unavailable, isA<PurchaseUnavailable>());
      expect(gateway.opened, 0);
      expect(billing.requests, 0);
    },
  );
}
