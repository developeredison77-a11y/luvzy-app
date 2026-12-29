// The wallet page with Google Play billing: Play prices on the packs, packs
// Play does not sell are disabled, the purchase request carries the flags.
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/create_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_packages.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_orders.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_transactions.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/query_play_products.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/report_coin_order_failure.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/watch_wallet_changes.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_event.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_event.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/pages/wallet_page.dart';

import '../../fakes/support/module_test_kit.dart';
import '../../fakes/wallet/wallet_kit.dart';
import '../../helpers/pump_app.dart';

class _CallActivity implements WatchCallActivity {
  @override
  Stream<CallActivity> call() => const Stream.empty();
}

class _Spy extends BlocObserver {
  final requests = <PurchaseRequested>[];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (event is PurchaseRequested) requests.add(event);
  }
}

Map<String, Object?> _pack(int id, String code, String product) => {
  'id': id,
  'code': code,
  'name': code,
  'coins': 100,
  'bonus_coins': 0,
  'total_coins': 100,
  'price_minor': 2000 + id,
  'currency': 'INR',
  'play_product_id': product,
};

void main() {
  final en = appText;
  final spy = _Spy();
  final previous = Bloc.observer;
  setUp(() => Bloc.observer = spy);
  tearDown(() {
    Bloc.observer = previous;
    spy.requests.clear();
  });

  testWidgets('shows Play prices, disables unsold packs and sends the flags', (
    tester,
  ) async {
    final kit = ModuleTestKit();
    kit.adapter
      ..reply('GET', '/wallet', 200, {
        'data': {
          'balance': 5,
          'payments': {
            'enabled': true,
            'provider': 'razorpay',
            'platform': 'android',
            'play_billing': {
              'enabled': true,
              'alternative_billing': true,
              'obfuscated_account_id': 'acc',
            },
          },
        },
      })
      ..reply('GET', '/wallet/packages', 200, {
        'data': [
          _pack(1, 'STARTER', 'coins_starter'),
          _pack(2, 'BIG', 'coins_big'),
        ],
      })
      ..reply('GET', '/wallet/transactions', 200, {
        'data': <Object?>[],
        'meta': {'current_page': 1, 'last_page': 1},
      })
      ..reply('GET', '/wallet/orders', 200, {
        'data': <Object?>[],
        'meta': {'current_page': 1, 'last_page': 1},
      });
    final repository = WalletRepositoryImpl(
      WalletRemoteDataSource(kit.api),
      kit.hub,
    );
    final play = FakePlayBilling()
      ..products = const [
        PlayProduct(
          productId: 'coins_starter',
          formattedPrice: 'Rs 19.00',
          priceMicros: 19000000,
          currencyCode: 'INR',
        ),
      ];
    final gateway = FakeRazorpayGateway();
    final wallet = WalletBloc(
      getSummary: GetWalletSummary(repository),
      getPackages: GetCoinPackages(repository),
      getTransactions: GetWalletTransactions(repository),
      getOrders: GetWalletOrders(repository),
      watchChanges: WatchWalletChanges(repository),
      watchCallActivity: _CallActivity(),
      queryPlayProducts: QueryPlayProducts(
        play,
        userChoiceEnabled: () => false,
      ),
      platformName: () => 'android',
    )..add(const WalletStarted());
    final purchase = PurchaseBloc(
      checkoutEnabled: true,
      gateway: gateway,
      billing: FakeAlternativeBilling(),
      createOrder: CreateCoinOrder(repository),
      verifyOrder: VerifyCoinOrder(repository),
      reportFailure: ReportCoinOrderFailure(repository),
      getOrder: GetCoinOrder(repository),
      // Not Android here: only the request's flags are looked at.
      platformName: () => 'ios',
    );
    addTearDown(() async {
      await wallet.close();
      await purchase.close();
      await gateway.controller.close();
      await play.controller.close();
      await kit.dispose();
    });
    useTallScreen(tester);
    await pumpApp(
      tester,
      const WalletPage(checkoutEnabled: true),
      scaffold: false,
      providers: [
        BlocProvider<WalletBloc>.value(value: wallet),
        BlocProvider<PurchaseBloc>.value(value: purchase),
      ],
    );
    await tester.pumpAndSettle();

    // The Play price replaces the server price; the unsold pack shows none.
    expect(find.text('Rs 19.00'), findsOneWidget);
    expect(find.text('₹20.01'), findsNothing);
    expect(find.text('₹20.02'), findsNothing);
    expect(find.text('—'), findsOneWidget);
    expect(play.productQueries, 1);

    // The pack Play does not sell cannot be bought.
    await tester.ensureVisible(find.text('—'));
    await tester.tap(find.text('—'));
    await tester.pumpAndSettle();
    expect(find.text(en.walletConfirmPackTitle), findsNothing);
    expect(spy.requests, isEmpty);

    await tester.ensureVisible(find.text('Rs 19.00'));
    await tester.tap(find.text('Rs 19.00'));
    await tester.pumpAndSettle();
    expect(find.text(en.walletConfirmPackTitle), findsOneWidget);
    await tester.tap(find.text(en.walletConfirmPackConfirm));
    await tester.pumpAndSettle();

    final request = spy.requests.single;
    expect(request.package.playProductId, 'coins_starter');
    expect(request.playBilling, isTrue);
    expect(request.alternativeBilling, isTrue);
    expect(request.platform, 'android');
  });

  Future<void> pumpLocked(
    WidgetTester tester, {
    required Map<String, Object?> payments,
  }) async {
    final kit = ModuleTestKit();
    kit.adapter
      ..reply('GET', '/wallet', 200, {
        'data': {'balance': 5, 'payments': payments},
      })
      ..reply('GET', '/wallet/packages', 200, {
        'data': [_pack(1, 'STARTER', 'coins_starter')],
      })
      ..reply('GET', '/wallet/transactions', 200, {
        'data': <Object?>[],
        'meta': {'current_page': 1, 'last_page': 1},
      });
    final repository = WalletRepositoryImpl(
      WalletRemoteDataSource(kit.api),
      kit.hub,
    );
    final wallet = WalletBloc(
      getSummary: GetWalletSummary(repository),
      getPackages: GetCoinPackages(repository),
      getTransactions: GetWalletTransactions(repository),
      getOrders: GetWalletOrders(repository),
      watchChanges: WatchWalletChanges(repository),
      watchCallActivity: _CallActivity(),
      queryPlayProducts: QueryPlayProducts(
        FakePlayBilling()
          ..products = const [
            PlayProduct(
              productId: 'coins_starter',
              formattedPrice: 'Rs 19.00',
              priceMicros: 19000000,
              currencyCode: 'INR',
            ),
          ],
        userChoiceEnabled: () => false,
      ),
      platformName: () => 'android',
    )..add(const WalletStarted());
    final gateway = FakeRazorpayGateway();
    final purchase = PurchaseBloc(
      checkoutEnabled: false,
      gateway: gateway,
      billing: FakeAlternativeBilling(),
      createOrder: CreateCoinOrder(repository),
      verifyOrder: VerifyCoinOrder(repository),
      reportFailure: ReportCoinOrderFailure(repository),
      getOrder: GetCoinOrder(repository),
      platformName: () => 'ios',
    );
    addTearDown(() async {
      await wallet.close();
      await purchase.close();
      await gateway.controller.close();
      await kit.dispose();
    });
    useTallScreen(tester);
    // The release build: the Razorpay lock (checkoutEnabled) is closed.
    await pumpApp(
      tester,
      const WalletPage(checkoutEnabled: false),
      scaffold: false,
      providers: [
        BlocProvider<WalletBloc>.value(value: wallet),
        BlocProvider<PurchaseBloc>.value(value: purchase),
      ],
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'release lock closed, payments.enabled false, Play billing on: packs can '
    'be bought and there is no lock note',
    (tester) async {
      await pumpLocked(
        tester,
        payments: {
          'enabled': false,
          'platform': 'android',
          'play_billing': {'enabled': true, 'obfuscated_account_id': 'acc'},
        },
      );

      expect(find.text(en.walletPurchasesUnavailableTitle), findsNothing);
      await tester.ensureVisible(find.text('Rs 19.00'));
      await tester.tap(find.text('Rs 19.00'));
      await tester.pumpAndSettle();
      expect(find.text(en.walletConfirmPackTitle), findsOneWidget);
      await tester.tap(find.text(en.walletConfirmPackConfirm));
      await tester.pumpAndSettle();

      final request = spy.requests.single;
      expect(request.playBilling, isTrue);
      expect(request.platform, 'android');
    },
  );

  testWidgets(
    'release lock closed and no Play billing: the lock note stays and packs '
    'cannot be bought',
    (tester) async {
      await pumpLocked(
        tester,
        payments: {'enabled': false, 'platform': 'android'},
      );

      expect(find.text(en.walletPurchasesUnavailableTitle), findsOneWidget);
      await tester.ensureVisible(find.text('₹20.01'));
      await tester.tap(find.text('₹20.01'));
      await tester.pumpAndSettle();
      expect(find.text(en.walletConfirmPackTitle), findsNothing);
      expect(spy.requests, isEmpty);
    },
  );
}
