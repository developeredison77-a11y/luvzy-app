// Port of the wallet scenarios of test/screens_test.dart (3 testWidgets):
//  - 'wallet shows server balance, packs, history and starts Checkout'
//      -> 'shows the server balance, packs and history and starts Checkout'
//  - 'wallet shows the unavailable state when payments are off'
//      -> 'shows the unavailable state when the server has payments off'
//  - 'wallet shows neutral copy when the lock is off'
//      -> 'shows neutral copy when the checkout lock is off'
import 'dart:async';

import 'package:flutter/material.dart' show CustomScrollView, Size;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';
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

import '../../fakes/core/fake_http_adapter.dart';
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
  Future<AlternativeBillingResult> chooseBilling(
    pack, {
    PlayOrder? playOrder,
  }) async => const AlternativeBillingUnavailable();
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
  PurchaseTimings timings = const PurchaseTimings(),
  bool tall = true,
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
    timings: timings,
    // Tests run as Android, whose billing branch is closed.
    platformName: () => 'ios',
  );
  addTearDown(() async {
    await wallet.close();
    await purchase.close();
    await gateway.controller.close();
    await kit.dispose();
  });
  if (tall) {
    useTallScreen(tester);
  } else {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }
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

/// Pumps a little while the buying tile shows its (endless) spinner, which
/// would make pumpAndSettle time out.
Future<void> _pumpWhileBusy(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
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
      expect(find.text('110'), findsOneWidget);
      expect(find.text('10% More'), findsOneWidget);
      expect(find.text('₹20.00'), findsOneWidget);
      expect(find.text('Popular'), findsOneWidget);
      expect(find.text(en.walletCheckoutTestTitle), findsOneWidget);
      expect(find.text('Coin purchase · Starter'), findsOneWidget);
      expect(find.text('+110'), findsOneWidget);

      await tester.ensureVisible(find.text('₹20.00'));
      await tester.tap(find.text('₹20.00'));
      await tester.pumpAndSettle();
      expect(find.text(en.walletConfirmPackTitle), findsOneWidget);
      await tester.tap(find.text(en.walletConfirmPackConfirm));
      await _pumpWhileBusy(tester);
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

  // Ports of the purchase-result and Load more scenarios of
  // test/wallet_purchase_test.dart that need the page (toast, wallet refresh).
  group('after Checkout', () {
    const pack = {
      'id': 1,
      'code': 'STARTER',
      'name': 'Starter',
      'coins': 100,
      'bonus_coins': 10,
      'total_coins': 110,
      'price_minor': 2000,
      'currency': 'INR',
    };
    const checkout = {
      'key': 'rzp_test_abc',
      'order_id': 'order_ABC',
      'amount': 2000,
      'currency': 'INR',
      'name': 'Luvzy',
      'description': 'Starter · 110 coins',
      'prefill': {},
      'notes': {},
    };
    Map<String, Object?> order(String status) => {
      'id': 12,
      'status': status,
      'package_name': 'Starter',
      'coins': 110,
      'amount_minor': 2000,
      'currency': 'INR',
    };

    /// A wallet whose balance is the next of [balances] on each read.
    void stubWallet(ModuleTestKit kit, List<int> balances) {
      var reads = 0;
      kit.adapter
        ..on('GET', '/wallet', (_) {
          final balance = balances[reads < balances.length ? reads : 0];
          reads++;
          return FakeResponse.json(
            200,
            _wallet(balance, {'enabled': true, 'provider': 'razorpay'}),
          );
        })
        ..reply('GET', '/wallet/packages', 200, {
          'data': [pack],
        })
        ..reply('GET', '/wallet/transactions', 200, _empty())
        ..reply('GET', '/wallet/orders', 200, _empty())
        ..reply('POST', '/wallet/orders', 201, {
          'data': {'order': order('created'), 'checkout': checkout},
        });
    }

    Future<void> buyPack(WidgetTester tester) async {
      await tester.ensureVisible(find.text('₹20.00'));
      await tester.tap(find.text('₹20.00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.walletConfirmPackConfirm));
      await _pumpWhileBusy(tester);
    }

    testWidgets(
      'a verified purchase shows the new balance and the coins added',
      (tester) async {
        final kit = ModuleTestKit();
        stubWallet(kit, [610]);
        kit.adapter.reply('POST', '/wallet/orders/12/verify', 200, {
          'data': {
            'order': order('paid'),
            'wallet': {'balance': 720},
          },
        });
        final gateway = await _pumpWallet(tester, kit, checkout: true);
        expect(find.text('610'), findsOneWidget);
        await buyPack(tester);
        expect(gateway.opened, hasLength(1));

        gateway.controller.add(
          const RazorpaySuccess(
            paymentId: 'pay_1',
            orderId: 'order_ABC',
            signature: 'sig',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('720'), findsOneWidget);
        expect(find.text('610'), findsNothing);
        expect(find.text(en.walletPurchaseCoinsAdded('110')), findsOneWidget);
        // The server sent the balance, so the wallet is not read again.
        expect(kit.adapter.sent('GET', '/wallet'), hasLength(1));
        await settleToasts(tester);
      },
    );

    testWidgets('a paid purchase without a balance re-reads the wallet', (
      tester,
    ) async {
      final kit = ModuleTestKit();
      stubWallet(kit, [610, 720]);
      var polls = 0;
      kit.adapter
        ..reply('POST', '/wallet/orders/12/verify', 202, {
          'data': {'order': order('processing')},
        })
        ..on('GET', '/wallet/orders/12', (_) {
          polls++;
          return FakeResponse.json(200, {
            'data': {'order': order(polls < 2 ? 'processing' : 'paid')},
          });
        });
      final gateway = await _pumpWallet(
        tester,
        kit,
        checkout: true,
        timings: const PurchaseTimings(
          pollInterval: Duration(seconds: 2),
          maxPolls: 3,
        ),
      );
      await buyPack(tester);

      gateway.controller.add(
        const RazorpaySuccess(
          paymentId: 'pay_1',
          orderId: 'order_ABC',
          signature: 'sig',
        ),
      );
      await tester.pump();
      expect(polls, 0, reason: 'the first poll waits for the interval');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(polls, 2);
      expect(find.text(en.walletPurchaseCoinsAdded('110')), findsOneWidget);
      expect(kit.adapter.sent('GET', '/wallet'), hasLength(2));
      expect(find.text('720'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets(
      'a payment that never settles shows pending and re-reads the wallet',
      (tester) async {
        final kit = ModuleTestKit();
        stubWallet(kit, [610]);
        kit.adapter
          ..reply('POST', '/wallet/orders/12/verify', 202, {
            'data': {'order': order('processing')},
          })
          ..reply('GET', '/wallet/orders/12', 200, {
            'data': {'order': order('processing')},
          });
        final gateway = await _pumpWallet(
          tester,
          kit,
          checkout: true,
          timings: const PurchaseTimings(
            pollInterval: Duration(seconds: 2),
            maxPolls: 3,
          ),
        );
        await buyPack(tester);

        gateway.controller.add(
          const RazorpaySuccess(
            paymentId: 'pay_1',
            orderId: 'order_ABC',
            signature: 'sig',
          ),
        );
        await tester.pump();
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(seconds: 2));
        }
        await tester.pumpAndSettle();
        expect(kit.adapter.sent('GET', '/wallet/orders/12'), hasLength(3));
        expect(find.text(en.walletPurchasePending), findsOneWidget);
        expect(kit.adapter.sent('GET', '/wallet').length, greaterThan(1));
        await settleToasts(tester);
      },
    );

    testWidgets('dismissing Checkout shows the cancelled notice', (
      tester,
    ) async {
      final kit = ModuleTestKit();
      stubWallet(kit, [610]);
      kit.adapter.reply('POST', '/wallet/orders/12/failure', 200, {});
      final gateway = await _pumpWallet(tester, kit, checkout: true);
      await buyPack(tester);

      gateway.controller.add(
        const RazorpayFailure(
          code: 2,
          message: 'Payment cancelled',
          cancelled: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(en.walletPurchaseCancelled), findsOneWidget);
      expect(
        kit.adapter.sent('POST', '/wallet/orders/12/failure').single.json,
        containsPair('reason', 'cancelled'),
      );
      await settleToasts(tester);
    });
  });

  group('infinite scroll', () {
    Map<String, Object?> row(int id) => {
      'id': '$id',
      'direction': id.isEven ? 'debit' : 'credit',
      'coins': 110,
      'balance_after': 610,
      'type': 'purchase',
      'description': 'Entry $id',
      'created_at': '2026-11-19T10:00:00+00:00',
    };

    Map<String, Object?> orderRow(int id) => {
      'id': id,
      'status': 'paid',
      'package_name': 'Pack $id',
      'coins': 110,
      'amount_minor': 2000,
      'currency': 'INR',
    };

    /// A ledger of [pages] pages of [perPage] rows, ids descending. [gate]
    /// answers a page later; [failOnce] makes that page fail one time.
    void stubLedger(
      ModuleTestKit kit, {
      int pages = 3,
      int perPage = 20,
      Map<int, Completer<void>> gate = const {},
      Set<int> failOnce = const {},
    }) {
      final failed = <int>{};
      kit.adapter
        ..reply(
          'GET',
          '/wallet',
          200,
          _wallet(610, {'enabled': true, 'provider': 'razorpay'}),
        )
        ..reply('GET', '/wallet/packages', 200, {'data': []})
        ..reply('GET', '/wallet/orders', 200, _empty())
        ..on('GET', '/wallet/transactions', (request) async {
          final page = int.parse(request.uri.queryParameters['page']!);
          await gate[page]?.future;
          if (failOnce.contains(page) && failed.add(page)) {
            return FakeResponse.json(500, {'message': 'Server error'});
          }
          final total = pages * perPage;
          return FakeResponse.json(200, {
            'data': [
              for (var i = 0; i < perPage; i++)
                row(total - (page - 1) * perPage - i),
            ],
            'meta': {
              'current_page': page,
              'last_page': pages,
              'per_page': perPage,
              'total': total,
            },
          });
        });
    }

    List<String?> pagesAsked(
      ModuleTestKit kit, [
      String path = '/wallet/transactions',
    ]) => kit.adapter
        .sent('GET', path)
        .map((r) => r.uri.queryParameters['page'])
        .toList();

    Future<void> scrollToEnd(WidgetTester tester, {int times = 8}) async {
      for (var i = 0; i < times; i++) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -2500),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    testWidgets(
      'loads the next pages near the bottom, with no button and no request '
      'after the last page',
      (tester) async {
        final kit = ModuleTestKit();
        stubLedger(kit);
        await _pumpWallet(tester, kit, checkout: true, tall: false);
        expect(pagesAsked(kit), ['1']);
        expect(find.text('Load more'), findsNothing);

        await scrollToEnd(tester);
        expect(pagesAsked(kit), ['1', '2', '3']);
        expect(find.text('Entry 1'), findsOneWidget);
        expect(find.text('Load more'), findsNothing);

        await scrollToEnd(tester, times: 3);
        expect(pagesAsked(kit), ['1', '2', '3']);
      },
    );

    testWidgets(
      'keeps one request in flight under rapid drags and shows the skeleton '
      'footer',
      (tester) async {
        final kit = ModuleTestKit();
        final gate = {2: Completer<void>()};
        stubLedger(kit, gate: gate);
        await _pumpWallet(tester, kit, checkout: true, tall: false);

        for (var i = 0; i < 6; i++) {
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -2500),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(pagesAsked(kit), ['1', '2']);
        expect(find.byType(PageSkeleton), findsOneWidget);

        gate[2]!.complete();
        await tester.pumpAndSettle();
        expect(pagesAsked(kit).where((p) => p == '2'), hasLength(1));
        expect(find.byType(PageSkeleton), findsNothing);
      },
    );

    testWidgets(
      'a failed page shows Try again and appends without duplicates after it',
      (tester) async {
        final kit = ModuleTestKit();
        stubLedger(kit, pages: 2, failOnce: {2});
        await _pumpWallet(tester, kit, checkout: true, tall: false);

        await scrollToEnd(tester, times: 4);
        expect(find.text(en.discoveryListTryAgain), findsOneWidget);
        expect(pagesAsked(kit), ['1', '2'], reason: 'a failure pauses loading');

        await tester.tap(find.text(en.discoveryListTryAgain));
        await tester.pumpAndSettle();
        expect(find.text(en.discoveryListTryAgain), findsNothing);
        await scrollToEnd(tester, times: 4);
        expect(find.text('Entry 1'), findsOneWidget);
        expect(pagesAsked(kit), ['1', '2', '2']);
      },
    );

    testWidgets('a short first page keeps loading until the screen fills', (
      tester,
    ) async {
      final kit = ModuleTestKit();
      stubLedger(kit, pages: 4, perPage: 2);
      await _pumpWallet(tester, kit, checkout: true);
      expect(pagesAsked(kit), ['1', '2', '3', '4']);
      expect(find.text('Entry 8'), findsOneWidget);
    });

    testWidgets(
      'Orders loads on first open, pages on its own and the tabs keep their '
      'rows',
      (tester) async {
        final kit = ModuleTestKit();
        stubLedger(kit, pages: 2);
        kit.adapter.on('GET', '/wallet/orders', (request) {
          final page = int.parse(request.uri.queryParameters['page']!);
          return FakeResponse.json(200, {
            'data': [
              for (var i = 0; i < 20; i++) orderRow(40 - (page - 1) * 20 - i),
            ],
            'meta': {'current_page': page, 'last_page': 2, 'per_page': 20},
          });
        });
        await _pumpWallet(tester, kit, checkout: true, tall: false);
        expect(kit.adapter.sent('GET', '/wallet/orders'), isEmpty);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
        await tester.pumpAndSettle();
        await tester.tap(find.text(en.walletOrdersHeading));
        await tester.pumpAndSettle();
        expect(pagesAsked(kit, '/wallet/orders'), ['1']);
        expect(pagesAsked(kit), ['1'], reason: 'History is not asked again');

        await scrollToEnd(tester);
        expect(pagesAsked(kit, '/wallet/orders'), ['1', '2']);
        expect(pagesAsked(kit), ['1']);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, 6000));
        await tester.pumpAndSettle();
        await tester.tap(find.text(en.walletHistoryHeading));
        await tester.pumpAndSettle();
        expect(pagesAsked(kit), ['1']);
        expect(pagesAsked(kit, '/wallet/orders'), ['1', '2']);
      },
    );

    testWidgets(
      'a tab opened for the first time keeps the tab switch in place and a '
      'tab shown before restores its offset',
      (tester) async {
        final kit = ModuleTestKit();
        stubLedger(kit, pages: 1);
        await _pumpWallet(tester, kit, checkout: true, tall: false);
        final orders = find.text(en.walletOrdersHeading);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pumpAndSettle();
        final switchTop = tester.getTopLeft(orders).dy;
        expect(switchTop, inInclusiveRange(0, 800));

        await tester.tap(orders);
        await tester.pumpAndSettle();
        expect(orders, findsOneWidget);
        expect(tester.getTopLeft(orders).dy, closeTo(switchTop, 1));

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -60));
        await tester.pumpAndSettle();
        await tester.tap(find.text(en.walletHistoryHeading));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(orders).dy, closeTo(switchTop, 1));
      },
    );
  });
}
