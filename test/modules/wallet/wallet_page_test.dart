// Port of the wallet scenarios of test/screens_test.dart (3 testWidgets):
//  - 'wallet shows server balance, packs, history and starts Checkout'
//      -> 'shows the server balance, packs and history and starts Checkout'
//  - 'wallet shows the unavailable state when payments are off'
//      -> 'shows the unavailable state when the server has payments off'
//  - 'wallet shows neutral copy when the lock is off'
//      -> 'shows neutral copy when the checkout lock is off'
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:luvzy_app/modules/wallet/domain/services/alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/razorpay_gateway.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/create_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_packages.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_orders.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_transactions.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/report_coin_order_failure.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/watch_wallet_changes.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_event.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/pages/wallet_page.dart';

import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

class _CallActivity implements WatchCallActivity {
  final controller = StreamController<CallActivity>.broadcast();

  @override
  Stream<CallActivity> call() => controller.stream;
}

class _Gateway implements RazorpayGateway {
  final controller = StreamController<RazorpayEvent>.broadcast();
  final opened = <Map<String, Object?>>[];

  @override
  Stream<RazorpayEvent> get events => controller.stream;

  @override
  void open(Map<String, Object?> options) => opened.add(options);

  @override
  void dispose() => controller.close();
}

class _Billing implements AlternativeBillingChoice {
  @override
  Future<AlternativeBillingResult> chooseBilling(pack) async =>
      const AlternativeBillingUnavailable();
}

Map<String, Object?> _wallet(int balance, Map<String, Object?> payments) => {
  'data': {'balance': balance, 'payments': payments},
};

Map<String, Object?> _empty() => {
  'data': <Object?>[],
  'meta': {'current_page': 1, 'last_page': 1},
};

/// The wallet page over [kit]'s fake API with [checkout] as the `.env`
/// checkout lock.
Future<_Gateway> _pumpWallet(
  WidgetTester tester,
  ModuleTestKit kit, {
  required bool checkout,
}) async {
  final repository = WalletRepositoryImpl(
    WalletRemoteDataSource(kit.api),
    kit.hub,
  );
  final gateway = _Gateway();
  final wallet = WalletBloc(
    getSummary: GetWalletSummary(repository),
    getPackages: GetCoinPackages(repository),
    getTransactions: GetWalletTransactions(repository),
    getOrders: GetWalletOrders(repository),
    watchChanges: WatchWalletChanges(repository),
    watchCallActivity: _CallActivity(),
  )..add(const WalletStarted());
  final purchase = PurchaseBloc(
    checkoutEnabled: checkout,
    gateway: gateway,
    billing: _Billing(),
    createOrder: CreateCoinOrder(repository),
    verifyOrder: VerifyCoinOrder(repository),
    reportFailure: ReportCoinOrderFailure(repository),
    getOrder: GetCoinOrder(repository),
    // Tests run as Android, whose billing branch is closed.
    platformName: () => 'ios',
  );
  addTearDown(() async {
    await wallet.close();
    await purchase.close();
    await gateway.controller.close();
    await kit.dispose();
  });
  useTallScreen(tester);
  await pumpApp(
    tester,
    WalletPage(checkoutEnabled: checkout),
    scaffold: false,
    providers: [
      BlocProvider<WalletBloc>.value(value: wallet),
      BlocProvider<PurchaseBloc>.value(value: purchase),
    ],
  );
  await tester.pumpAndSettle();
  return gateway;
}

void main() {
  final en = appText;

  testWidgets(
    'shows the server balance, packs and history and starts Checkout',
    (tester) async {
      final kit = ModuleTestKit();
      kit.adapter
        ..reply(
          'GET',
          '/wallet',
          200,
          _wallet(610, {
            'enabled': true,
            'provider': 'razorpay',
            'mode': 'test',
          }),
        )
        ..reply('GET', '/wallet/packages', 200, {
          'data': [
            {
              'id': 1,
              'code': 'STARTER',
              'name': 'Starter',
              'coins': 100,
              'bonus_coins': 10,
              'total_coins': 110,
              'price_minor': 2000,
              'currency': 'INR',
              'label': 'Popular',
            },
          ],
        })
        ..reply('GET', '/wallet/transactions', 200, {
          'data': [
            {
              'id': '55',
              'direction': 'credit',
              'coins': 110,
              'balance_after': 610,
              'type': 'purchase',
              'description': 'Coin purchase · Starter',
              'created_at': '2026-11-19T10:00:00+00:00',
            },
          ],
          'meta': {
            'current_page': 1,
            'last_page': 1,
            'per_page': 20,
            'total': 1,
          },
        })
        ..reply('GET', '/wallet/orders', 200, _empty())
        ..reply('POST', '/wallet/orders', 201, {
          'data': {
            'order': {'id': 12, 'status': 'created', 'coins': 110},
            'checkout': {
              'key': 'rzp_test_abc',
              'order_id': 'order_ABC',
              'amount': 2000,
              'currency': 'INR',
              'name': 'Luvzy',
              'description': 'Starter · 110 coins',
              'prefill': {},
              'notes': {},
            },
          },
        });
      final gateway = await _pumpWallet(tester, kit, checkout: true);

      expect(find.text('610'), findsOneWidget);
      expect(find.text(en.walletPackTotalCoins('110')), findsOneWidget);
      expect(
        find.text(en.walletPackCoinsWithBonus('100', '10')),
        findsOneWidget,
      );
      expect(find.text('₹20'), findsOneWidget);
      expect(find.text('Popular'), findsOneWidget);
      expect(find.text(en.walletCheckoutTestTitle), findsOneWidget);
      expect(find.text('Coin purchase · Starter'), findsOneWidget);
      expect(find.text('+110'), findsOneWidget);

      await tester.ensureVisible(find.text(en.walletPackGetCoins));
      await tester.tap(find.text(en.walletPackGetCoins));
      await tester.pumpAndSettle();
      expect(find.text(en.walletConfirmPackTitle), findsOneWidget);
      await tester.tap(find.text(en.walletConfirmPackConfirm));
      await tester.pumpAndSettle();
      expect(gateway.opened.single['order_id'], 'order_ABC');
      expect(gateway.opened.single['key'], 'rzp_test_abc');
    },
  );

  testWidgets('shows the unavailable state when the server has payments off', (
    tester,
  ) async {
    final kit = ModuleTestKit();
    kit.adapter
      ..reply(
        'GET',
        '/wallet',
        200,
        _wallet(5, {'enabled': false, 'provider': null, 'mode': null}),
      )
      ..reply('GET', '/wallet/packages', 200, {'data': []})
      ..reply('GET', '/wallet/transactions', 200, _empty())
      ..reply('GET', '/wallet/orders', 200, _empty());
    final gateway = await _pumpWallet(tester, kit, checkout: true);

    expect(find.text(en.walletPurchasesUnavailableTitle), findsOneWidget);
    expect(find.text(en.walletPurchasesUnavailableMessage), findsOneWidget);
    expect(find.text(en.walletHistoryEmptyTitle), findsOneWidget);
    expect(gateway.opened, isEmpty);
  });

  testWidgets('shows neutral copy when the checkout lock is off', (
    tester,
  ) async {
    final kit = ModuleTestKit();
    kit.adapter
      ..reply(
        'GET',
        '/wallet',
        200,
        _wallet(5, {'enabled': true, 'provider': 'razorpay'}),
      )
      ..reply('GET', '/wallet/packages', 200, {'data': []})
      ..reply('GET', '/wallet/transactions', 200, _empty())
      ..reply('GET', '/wallet/orders', 200, _empty());
    await _pumpWallet(tester, kit, checkout: false);

    expect(find.text(en.walletPurchasesUnavailableTitle), findsOneWidget);
    expect(find.text(en.walletPurchasesNotInAppMessage), findsOneWidget);
    expect(kit.adapter.sent('POST', '/wallet/orders'), isEmpty);
  });
}
