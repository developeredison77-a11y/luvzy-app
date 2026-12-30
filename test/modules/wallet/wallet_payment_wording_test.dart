// The wallet page's payment wording, per path: Razorpay as it always was,
// Google Play without any Razorpay or test-mode words, and no purchase
// without Play's own price.
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_state.dart';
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

/// A purchase that records the request and stays in progress.
class _StuckPurchaseBloc extends PurchaseBloc {
  _StuckPurchaseBloc(
    WalletRepositoryImpl repository,
    FakeRazorpayGateway gateway,
  ) : super(
        checkoutEnabled: true,
        gateway: gateway,
        billing: FakeAlternativeBilling(),
        createOrder: CreateCoinOrder(repository),
        verifyOrder: VerifyCoinOrder(repository),
        reportFailure: ReportCoinOrderFailure(repository),
        getOrder: GetCoinOrder(repository),
      );

  final requests = <PurchaseRequested>[];

  @override
  void add(PurchaseEvent event) {
    if (event is PurchaseRequested) {
      requests.add(event);
      emit(const PurchaseInProgress(PurchasePhase.creatingOrder));
      return;
    }
    super.add(event);
  }
}

const _empty = <String, Object?>{
  'data': <Object?>[],
  'meta': {'current_page': 1, 'last_page': 1},
};

Future<_StuckPurchaseBloc> _pump(
  WidgetTester tester, {
  required bool playBilling,
  required String mode,
  FakePlayBilling? play,
  int summaryStatus = 200,
  bool start = true,
  bool enabled = true,
  bool checkoutEnabled = true,
}) async {
  final kit = ModuleTestKit();
  kit.adapter
    ..reply('GET', '/wallet', summaryStatus, {
      'data': {
        'balance': 5,
        'payments': {
          'enabled': enabled,
          'mode': mode,
          'platform': 'android',
          'play_billing': {
            'enabled': playBilling,
            'obfuscated_account_id': 'acc',
          },
        },
      },
    })
    ..reply('GET', '/wallet/packages', 200, {
      'data': [
        {
          'id': 1,
          'code': 'STARTER',
          'name': 'Starter',
          'coins': 100,
          'bonus_coins': 0,
          'total_coins': 100,
          'price_minor': 900,
          'currency': 'INR',
          'play_product_id': 'coins_starter',
        },
      ],
    })
    ..reply('GET', '/wallet/transactions', 200, _empty)
    ..reply('GET', '/wallet/orders', 200, _empty);
  final repository = WalletRepositoryImpl(
    WalletRemoteDataSource(kit.api),
    kit.hub,
  );
  final billing = play ?? FakePlayBilling();
  final wallet = WalletBloc(
    getSummary: GetWalletSummary(repository),
    getPackages: GetCoinPackages(repository),
    getTransactions: GetWalletTransactions(repository),
    getOrders: GetWalletOrders(repository),
    watchChanges: WatchWalletChanges(repository),
    watchCallActivity: _CallActivity(),
    queryPlayProducts: QueryPlayProducts(
      billing,
      userChoiceEnabled: () => false,
    ),
    platformName: () => 'android',
  );
  if (start) wallet.add(const WalletStarted());
  final gateway = FakeRazorpayGateway();
  final purchase = _StuckPurchaseBloc(repository, gateway);
  addTearDown(() async {
    await wallet.close();
    await purchase.close();
    await gateway.controller.close();
    await billing.controller.close();
    await kit.dispose();
  });
  useTallScreen(tester);
  await pumpApp(
    tester,
    WalletPage(checkoutEnabled: checkoutEnabled),
    scaffold: false,
    providers: [
      BlocProvider<WalletBloc>.value(value: wallet),
      BlocProvider<PurchaseBloc>.value(value: purchase),
    ],
  );
  // The loading page animates for as long as it loads.
  start ? await tester.pumpAndSettle() : await tester.pump();
  return purchase;
}

FakePlayBilling _selling() => FakePlayBilling()
  ..products = const [
    PlayProduct(
      productId: 'coins_starter',
      formattedPrice: '₹10.00',
      priceMicros: 10000000,
      currencyCode: 'INR',
    ),
  ];

Future<void> _tapPrice(WidgetTester tester, String price) async {
  await tester.ensureVisible(find.text(price));
  await tester.tap(find.text(price));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.text('Continue to payment'));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _noRazorpayWords() {
  for (final words in ['Razorpay', 'test mode', 'no real money']) {
    expect(find.textContaining(words), findsNothing, reason: words);
  }
}

void main() {
  const subtitle =
      'Top up your calling balance. Payments are handled by Razorpay.';
  const confirming =
      'Please keep this screen open while Razorpay and LUVZY confirm the '
      'payment.';

  for (final mode in ['test', 'live']) {
    testWidgets('Razorpay path, $mode mode: the wording as before', (
      tester,
    ) async {
      final test = mode == 'test';
      final purchase = await _pump(tester, playBilling: false, mode: mode);

      expect(find.text(subtitle), findsOneWidget);
      expect(
        find.text(test ? 'Razorpay test mode' : 'Secure checkout'),
        findsOneWidget,
      );
      expect(
        find.text(
          test
              ? 'Payments use Razorpay test mode. No real money is charged.'
              : 'Payments are processed securely by Razorpay. Your card or '
                    'UPI details never reach LUVZY.',
        ),
        findsOneWidget,
      );

      await _tapPrice(tester, '₹9.00');
      expect(
        find.text(
          'Buy 100 coins for ₹9.00? You will pay securely with Razorpay.'
          '${test ? ' Razorpay test mode is on, so no real money is charged.' : ''}',
        ),
        findsOneWidget,
      );
      await _confirm(tester);
      expect(purchase.requests, hasLength(1));
      expect(find.text(confirming), findsOneWidget);
    });
  }

  testWidgets('Play path with Razorpay in test mode: only Play wording and '
      "Play's price", (tester) async {
    final purchase = await _pump(
      tester,
      playBilling: true,
      mode: 'test',
      play: _selling(),
    );

    expect(
      find.text(
        'Top up your calling balance. Payments are handled by Google Play.',
      ),
      findsOneWidget,
    );
    expect(find.text('Google Play checkout'), findsOneWidget);
    expect(
      find.text(
        'Payments are processed by Google Play. LUVZY never sees your card '
        'or UPI details.',
      ),
      findsOneWidget,
    );
    _noRazorpayWords();

    expect(find.text('₹9.00'), findsNothing);
    await _tapPrice(tester, '₹10.00');
    expect(
      find.text('Buy 100 coins for ₹10.00? You will pay with Google Play.'),
      findsOneWidget,
    );
    _noRazorpayWords();

    await _confirm(tester);
    expect(purchase.requests.single.playBilling, isTrue);
    expect(
      find.text(
        'Please keep this screen open while Google Play and LUVZY confirm '
        'the payment.',
      ),
      findsOneWidget,
    );
    _noRazorpayWords();
  });

  testWidgets('Play path, price query failed: a placeholder, then a toast '
      'and a new query on tap', (tester) async {
    final play = _selling()
      ..productsError = const PlayBillingException('query_failed');
    final purchase = await _pump(
      tester,
      playBilling: true,
      mode: 'test',
      play: play,
    );
    expect(find.text('₹9.00'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Price not available yet')), findsOne);
    final queries = play.productQueries;
    play.productsError = null;

    await _tapPrice(tester, '—');

    expect(
      find.text(
        'The Google Play price for this pack is not available right now. '
        'Please try again in a moment.',
      ),
      findsOneWidget,
    );
    expect(find.text('Confirm coin pack'), findsNothing);
    expect(purchase.requests, isEmpty);
    expect(play.productQueries, queries + 1);
    expect(find.text('₹10.00'), findsOneWidget);
    _noRazorpayWords();
    await settleToasts(tester);
  });

  for (final closed in ['server', 'build lock']) {
    testWidgets('purchases closed by the $closed: no provider is named', (
      tester,
    ) async {
      await _pump(
        tester,
        playBilling: false,
        mode: 'test',
        enabled: closed != 'server',
        checkoutEnabled: closed != 'build lock',
      );

      expect(find.text('Top up your calling balance.'), findsOneWidget);
      expect(find.text('Purchases unavailable'), findsOneWidget);
      expect(find.text('Secure checkout'), findsNothing);
      _noRazorpayWords();
    });
  }

  testWidgets('summary failed: no provider is named', (tester) async {
    await _pump(tester, playBilling: true, mode: 'test', summaryStatus: 422);

    expect(find.text('Top up your calling balance.'), findsOneWidget);
    expect(find.text('Google Play checkout'), findsNothing);
    expect(find.text('Secure checkout'), findsNothing);
    _noRazorpayWords();
  });

  testWidgets('summary loading: no provider is named', (tester) async {
    await _pump(tester, playBilling: false, mode: 'test', start: false);

    expect(find.text('Top up your calling balance.'), findsOneWidget);
    expect(find.text('Secure checkout'), findsNothing);
    _noRazorpayWords();
  });
}
