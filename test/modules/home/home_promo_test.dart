// Home promo tests: the boy's coin packs (only when this build and the
// server allow purchases, badged packs first, a hand-swiped row) and the
// paid girl's plan rates (the server's numbers, no forecast), loaded once
// per Home load and pull to refresh, never on realtime hints.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_state.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_coin_packs_card.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_plan_rates_card.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/wallet/domain/services/razorpay_gateway.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/error_note.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/home/home_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../fakes/wallet/wallet_kit.dart';

class _Page {
  _Page(this.kit, this.home, this.router, this.purchase);

  final ModuleTestKit kit;
  final HomeKit home;
  final GoRouter router;
  final PurchaseRig purchase;
}

Future<_Page> _pump(
  WidgetTester tester, {
  String role = 'boy',
  bool checkout = false,
  bool? girlHint,
  void Function(HomeKit home)? setup,
}) async {
  useTallScreen(tester);
  final kit = ModuleTestKit();
  final home = HomeKit(kit, role: role, checkoutEnabled: checkout);
  setup?.call(home);
  final calls = CallHarness(role: role);
  final homeBloc = home.homeBloc()..add(HomeStarted(girlHint: girlHint));
  final railBloc = home.railBloc()..add(const StoriesRailStarted());
  // The wallet's purchase flow over the fake API and a fake Checkout.
  final purchase = PurchaseRig(kit, checkoutEnabled: checkout);
  addTearDown(() async {
    AppToast.dismiss();
    unawaited(homeBloc.close());
    unawaited(railBloc.close());
    unawaited(purchase.bloc.close());
    unawaited(purchase.gateway.controller.close());
    await calls.close(tester);
    await home.dispose();
    await kit.dispose();
  });
  final router = await pumpRouted(
    tester,
    mediaAuth: home.mediaAuth,
    initial: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => MultiBlocProvider(
          providers: [
            BlocProvider<HomeBloc>.value(value: homeBloc),
            BlocProvider<StoriesRailBloc>.value(value: railBloc),
            BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
            BlocProvider<PurchaseBloc>.value(value: purchase.bloc),
          ],
          child: Scaffold(body: HomePage(coinPacksOffered: checkout)),
        ),
      ),
      stubRoute(AppRoutes.wallet, 'page-wallet'),
      stubRoute(AppRoutes.hostPlans, 'page-host-plans'),
    ],
  );
  return _Page(kit, home, router, purchase);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

int _requests(_Page page, String path) =>
    page.kit.adapter.sent('GET', path).length;

void _packs(HomeKit home) {
  home.packs = [
    packJson(1, 100, 4900),
    packJson(2, 500, 19900, label: 'Welcome pack'),
    packJson(3, 1000, 39900),
    packJson(4, 2000, 74900, label: 'Best value'),
  ];
}

void _plan(HomeKit home) => home.hostPlan = hostPlanJson();

/// Coin packs Google Play sells: the server price (₹9) is not Play's.
void _playPacks(HomeKit home) {
  home
    ..paymentsEnabled = false
    ..playBillingEnabled = true
    ..packs = [packJson(1, 100, 900, playProductId: 'coins_100')];
}

const _playProduct = PlayProduct(
  productId: 'coins_100',
  formattedPrice: '₹10.00',
  priceMicros: 10000000,
  currencyCode: 'INR',
);

void main() {
  group('boy coin packs on Google Play', () {
    testWidgets('card and confirm show the price Play answered', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) {
          _playPacks(home);
          home.play.products = const [_playProduct];
        },
      );
      expect(find.textContaining('₹10.00'), findsOneWidget);
      expect(find.textContaining('₹9.00'), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('home-promo-pack-1')));
      expect(
        find.text(appText.walletConfirmPackMessagePlay('100', '₹10.00')),
        findsOneWidget,
      );
      expect(find.textContaining('Razorpay'), findsNothing);
      await tester.tap(find.text(appText.commonActionCancel));
      await tester.pumpAndSettle();
      expect(page.purchase.bloc.state, isA<PurchaseIdle>());
    });

    testWidgets('no Play price: a toast, no dialog, no purchase, and a new '
        'price query', (tester) async {
      final page = await _pump(
        tester,
        setup: (home) {
          _playPacks(home);
          home.play.productsError = const PlayBillingException('query_failed');
        },
      );
      expect(find.textContaining('₹9.00'), findsNothing);
      expect(find.text('100 coins · —'), findsOneWidget);
      final queries = page.home.play.productQueries;
      final states = <PurchaseState>[];
      final sub = page.purchase.bloc.stream.listen(states.add);
      addTearDown(sub.cancel);
      page.home.play
        ..productsError = null
        ..products = const [_playProduct];

      await _tap(tester, find.byKey(const ValueKey('home-promo-pack-1')));

      expect(find.text(appText.walletPlayPriceUnavailable), findsOneWidget);
      expect(find.text(appText.walletConfirmPackTitle), findsNothing);
      expect(states, isEmpty);
      expect(page.home.play.productQueries, queries + 1);
      expect(find.textContaining('₹10.00'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('boy coin packs', () {
    testWidgets('checkout disabled, not Android: no card, no requests', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final page = await _pump(tester, setup: _packs);
      expect(find.byType(BoyHomeCoinPacksCard), findsNothing);
      expect(_requests(page, '/wallet'), 0);
      expect(_requests(page, '/wallet/packages'), 0);
      expect(_requests(page, '/host/plans/current'), 0);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('release lock on Android, server not on Play: no card', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) {
          _packs(home);
          home.paymentsEnabled = false;
        },
      );
      expect(find.byType(BoyHomeCoinPacksCard), findsNothing);
      expect(_requests(page, '/wallet'), 1);
      // Only the summary is read: the packs are not fetched for nothing.
      expect(_requests(page, '/wallet/packages'), 0);
    });

    testWidgets(
      'checkout locked and payments.enabled false, Play billing on: the card '
      'shows',
      (tester) async {
        final page = await _pump(
          tester,
          setup: (home) {
            _packs(home);
            home.paymentsEnabled = false;
            home.playBillingEnabled = true;
          },
        );
        expect(find.byType(BoyHomeCoinPacksCard), findsOneWidget);
        expect(_requests(page, '/wallet'), 1);
      },
    );

    testWidgets('Play billing on but the build is not Android: no card', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final page = await _pump(
        tester,
        setup: (home) {
          _packs(home);
          home.paymentsEnabled = false;
          home.playBillingEnabled = true;
        },
      );
      expect(find.byType(BoyHomeCoinPacksCard), findsNothing);
      expect(_requests(page, '/wallet'), 0);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('payments disabled on the server: no card, packs ignored', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        checkout: true,
        setup: (home) {
          _packs(home);
          home.paymentsEnabled = false;
        },
      );
      expect(find.byType(BoyHomeCoinPacksCard), findsNothing);
      expect(_requests(page, '/wallet'), 1);
      // The packs are read beside the wallet (one round trip) and dropped.
      expect(_requests(page, '/wallet/packages'), 1);
    });

    testWidgets('while the packs load the card shows as bones, then packs', (
      tester,
    ) async {
      final gate = Completer<void>();
      final page = await _pump(
        tester,
        checkout: true,
        setup: (home) {
          _packs(home);
          home.kit.adapter.on('GET', '/wallet/packages', (_) async {
            await gate.future;
            return FakeResponse.json(200, {'data': home.packs});
          });
        },
      );
      // The other sections settled; the packs card is a placeholder.
      final bones = find.ancestor(
        of: find.byType(BoyHomeCoinPacksCard),
        matching: find.byType(PageSkeleton),
      );
      expect(bones, findsOneWidget);
      expect(find.bySemanticsLabel('Loading coin packs'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-promo-pack-2')), findsNothing);
      // Both reads were sent together, not one after the other.
      expect(_requests(page, '/wallet'), 1);
      expect(_requests(page, '/wallet/packages'), 1);
      gate.complete();
      await tester.pumpAndSettle();
      expect(bones, findsNothing);
      expect(find.byKey(const ValueKey('home-promo-pack-2')), findsOneWidget);
    });

    testWidgets('no placeholder in a build that sells no coins', (
      tester,
    ) async {
      await _pump(tester, setup: _packs);
      expect(find.byType(BoyHomeCoinPacksCard), findsNothing);
      expect(find.bySemanticsLabel('Loading coin packs'), findsNothing);
    });

    testWidgets('the role hint loads the packs once, not again', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        checkout: true,
        girlHint: false,
        setup: _packs,
      );
      expect(find.byKey(const ValueKey('home-promo-pack-2')), findsOneWidget);
      expect(_requests(page, '/wallet'), 1);
      expect(_requests(page, '/wallet/packages'), 1);
      expect(_requests(page, '/host/plans/current'), 0);
    });

    testWidgets('a wrong role hint is corrected by the profile', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        checkout: true,
        girlHint: true,
        setup: (home) {
          _packs(home);
          _plan(home);
        },
      );
      // The boy gets his packs, never the plan rates read for the hint.
      expect(find.byKey(const ValueKey('home-promo-pack-2')), findsOneWidget);
      expect(find.byType(HomePlanRatesCard), findsNothing);
      expect(_requests(page, '/wallet/packages'), 1);
    });

    testWidgets('badged packs show in a hand-swiped horizontal row', (
      tester,
    ) async {
      await _pump(tester, checkout: true, setup: _packs);
      expect(find.byType(BoyHomeCoinPacksCard), findsOneWidget);
      expect(find.text('Coin packs'), findsOneWidget);
      final list = tester.widget<ListView>(
        find.byKey(const ValueKey('home-promo-packs-list')),
      );
      expect(list.scrollDirection, Axis.horizontal);
      // Only the badged packs (2 and 4), in the server's order, with badge.
      expect(find.byKey(const ValueKey('home-promo-pack-1')), findsNothing);
      expect(find.byKey(const ValueKey('home-promo-pack-3')), findsNothing);
      expect(find.byKey(const ValueKey('home-promo-pack-2')), findsOneWidget);
      expect(find.text('Welcome pack'), findsOneWidget);
      expect(find.text('500 coins · ₹199.00'), findsOneWidget);
      expect(find.text('View all packs'), findsOneWidget);
    });

    testWidgets('the row scrolls by hand', (tester) async {
      await _pump(
        tester,
        checkout: true,
        setup: (home) => home.packs = [
          for (var i = 1; i <= 4; i++)
            packJson(i, i * 100, i * 1000, label: 'Badge $i'),
        ],
      );
      final first = tester.getTopLeft(
        find.byKey(const ValueKey('home-promo-pack-1')),
      );
      await tester.drag(
        find.byKey(const ValueKey('home-promo-packs-list')),
        const Offset(-150, 0),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-promo-pack-4')), findsOneWidget);
      expect(find.text('Badge 4'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('home-promo-pack-1'))).dx,
        lessThan(first.dx),
      );
    });

    testWidgets('View all packs opens the wallet', (tester) async {
      await _pump(tester, checkout: true, setup: _packs);
      await _tap(tester, find.text('View all packs'));
      expect(find.text('page-wallet'), findsOneWidget);
    });

    group('buying a pack on Home', () {
      const checkout = {
        'key': 'rzp_test_abc',
        'order_id': 'order_ABC',
        'amount': 19900,
        'currency': 'INR',
        'name': 'Luvzy',
        'description': 'Pack 2 · 500 coins',
        'prefill': {},
        'notes': {},
      };
      Map<String, Object?> order(String status) => {
        'id': 12,
        'status': status,
        'package_name': 'Pack 2',
        'coins': 500,
        'amount_minor': 19900,
        'currency': 'INR',
      };

      Future<void> pumpBusy(WidgetTester tester) async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      testWidgets('a pack asks to confirm, then pays and stays on Home', (
        tester,
      ) async {
        final page = await _pump(tester, checkout: true, setup: _packs);
        page.kit.adapter
          ..reply('POST', '/wallet/orders', 201, {
            'data': {'order': order('created'), 'checkout': checkout},
          })
          ..reply('POST', '/wallet/orders/12/verify', 200, {
            'data': {
              'order': order('paid'),
              'wallet': {'balance': 1110},
            },
          });
        await _tap(tester, find.byKey(const ValueKey('home-promo-pack-2')));
        // The wallet's own confirm dialog: coins and the server's price.
        expect(find.text(appText.walletConfirmPackTitle), findsOneWidget);
        expect(find.textContaining('500'), findsWidgets);
        expect(page.kit.adapter.sent('POST', '/wallet/orders'), isEmpty);

        await tester.tap(find.text(appText.walletConfirmPackConfirm));
        await pumpBusy(tester);
        final created = page.kit.adapter.sent('POST', '/wallet/orders').single;
        expect(jsonDecode(created.body!)['package_id'], 2);
        expect(page.purchase.gateway.opened.single['order_id'], 'order_ABC');
        // While Checkout is open no other pack can start a purchase.
        final card = tester.widget<BoyHomeCoinPacksCard>(
          find.byType(BoyHomeCoinPacksCard),
        );
        expect(card.onBuy, isNull);
        expect(card.busyId, 2);
        // Nor from the wallet: View all packs waits too.
        expect(card.onOpenWallet, isNull);

        final packReads = _requests(page, '/wallet/packages');
        page.purchase.gateway.emit(
          const RazorpaySuccess(
            paymentId: 'pay_1',
            orderId: 'order_ABC',
            signature: 'sig',
          ),
        );
        await tester.pumpAndSettle();
        expect(
          page.kit.adapter.sent('POST', '/wallet/orders/12/verify'),
          hasLength(1),
        );
        expect(
          find.text(appText.walletPurchaseCoinsAdded('500')),
          findsOneWidget,
        );
        // Still on Home; the packs reloaded quietly (the card stayed).
        expect(find.text('page-wallet'), findsNothing);
        expect(_requests(page, '/wallet/packages'), packReads + 1);
        expect(find.byKey(const ValueKey('home-promo-pack-2')), findsOneWidget);
        await settleToasts(tester);
      });

      testWidgets('cancelling the dialog buys nothing', (tester) async {
        final page = await _pump(tester, checkout: true, setup: _packs);
        await _tap(tester, find.byKey(const ValueKey('home-promo-pack-2')));
        await tester.tap(find.text(appText.commonActionCancel));
        await tester.pumpAndSettle();
        expect(page.kit.adapter.sent('POST', '/wallet/orders'), isEmpty);
        expect(page.purchase.gateway.opened, isEmpty);
        expect(find.text('page-wallet'), findsNothing);
      });

      testWidgets('a dismissed Checkout says so and frees the packs', (
        tester,
      ) async {
        final page = await _pump(tester, checkout: true, setup: _packs);
        page.kit.adapter
          ..reply('POST', '/wallet/orders', 201, {
            'data': {'order': order('created'), 'checkout': checkout},
          })
          ..reply('POST', '/wallet/orders/12/failure', 200, {
            'data': {'order': order('created')},
          });
        await _tap(tester, find.byKey(const ValueKey('home-promo-pack-2')));
        await tester.tap(find.text(appText.walletConfirmPackConfirm));
        await pumpBusy(tester);
        page.purchase.gateway.emit(
          const RazorpayFailure(code: 2, message: 'cancelled', cancelled: true),
        );
        await tester.pumpAndSettle();
        final card = tester.widget<BoyHomeCoinPacksCard>(
          find.byType(BoyHomeCoinPacksCard),
        );
        expect(card.onBuy, isNotNull);
        expect(card.busyId, isNull);
        await settleToasts(tester);
      });
    });

    testWidgets('nothing badged: the first three packs', (tester) async {
      final page = await _pump(
        tester,
        checkout: true,
        setup: (home) => home.packs = [
          for (var i = 1; i <= 5; i++) packJson(i, i * 100, i * 1000),
        ],
      );
      expect(page.kit.adapter.sent('GET', '/wallet/packages'), hasLength(1));
      final list = tester.widget<ListView>(
        find.byKey(const ValueKey('home-promo-packs-list')),
      );
      final delegate = list.childrenDelegate as SliverChildBuilderDelegate;
      // Three packs and their two separators.
      expect(delegate.estimatedChildCount, 5);
      expect(find.byKey(const ValueKey('home-promo-pack-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-promo-pack-2')), findsOneWidget);
    });

    testWidgets('a failing packs read leaves no card and no error', (
      tester,
    ) async {
      await _pump(
        tester,
        checkout: true,
        setup: (home) {
          _packs(home);
          home.kit.adapter.on(
            'GET',
            '/wallet/packages',
            (_) => FakeResponse.json(500, {'message': 'Boom.'}),
          );
        },
      );
      expect(find.byType(BoyHomeCoinPacksCard), findsNothing);
      expect(find.byType(ErrorNote), findsNothing);
    });

    testWidgets('loads once and never again on realtime hints', (tester) async {
      final page = await _pump(tester, checkout: true, setup: _packs);
      expect(_requests(page, '/wallet/packages'), 1);
      page.kit.pushUpdate(['home']);
      await letRealtimeArrive(tester);
      page.kit.pushUpdate(['wallet', 'spotlight', 'profile']);
      await letRealtimeArrive(tester);
      expect(_requests(page, '/wallet'), 1);
      expect(_requests(page, '/wallet/packages'), 1);
    });

    testWidgets('reads again on pull to refresh', (tester) async {
      final page = await _pump(tester, checkout: true, setup: _packs);
      expect(_requests(page, '/wallet/packages'), 1);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(_requests(page, '/home/likes-received'), 2);
      expect(_requests(page, '/wallet/packages'), 2);
    });
  });

  group('paid girl plan rates', () {
    testWidgets('shows the plan name and the server rates', (tester) async {
      await _pump(tester, role: 'girl', setup: _plan);
      expect(find.byType(HomePlanRatesCard), findsOneWidget);
      expect(find.text('Your plan rates · Gold'), findsOneWidget);
      expect(find.text('You earn ₹6 / min'), findsOneWidget);
      expect(find.text('You earn ₹4 / min'), findsOneWidget);
      expect(find.text('You earn ₹1.50 per 10-message chat'), findsOneWidget);
      expect(
        find.text(
          'Per-unit rates of your current plan. Not a forecast of earnings.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows skeleton while promo is loading', (tester) async {
      final gate = Completer<void>();
      await _pump(
        tester,
        role: 'girl',
        setup: (home) {
          _plan(home);
          home.kit.adapter.on('GET', '/host/plans/current', (_) async {
            await gate.future;
            return FakeResponse.json(200, {
              'data': {'plan': home.hostPlan, 'change_interval_days': 7},
            });
          });
        },
      );
      // Profile/other sections can settle while the promo is still in flight.
      expect(find.byType(PageSkeleton), findsWidgets);
      expect(find.byType(HomePlanRatesCard), findsOneWidget);
      expect(find.text('Your plan rates · Gold'), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Your plan rates · Gold'), findsOneWidget);
    });

    testWidgets('failed first load shows retry and reloads the card', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        role: 'girl',
        setup: (home) {
          _plan(home);
          home.kit.adapter.on(
            'GET',
            '/host/plans/current',
            (_) => throw DioException(
              type: DioExceptionType.connectionError,
              requestOptions: RequestOptions(path: '/host/plans/current'),
            ),
          );
        },
      );

      expect(
        find.byKey(const ValueKey('home-promo-rates-failed')),
        findsOneWidget,
      );
      expect(find.text('Your plan rates could not be loaded.'), findsOneWidget);
      expect(find.byType(HomePlanRatesCard), findsNothing);

      page.home.kit.adapter.on(
        'GET',
        '/host/plans/current',
        (_) => FakeResponse.json(200, {
          'data': {'plan': page.home.hostPlan, 'change_interval_days': 7},
        }),
      );
      await _tap(tester, find.text('Try again'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('home-promo-rates-failed')),
        findsNothing,
      );
      expect(find.byType(HomePlanRatesCard), findsOneWidget);
      expect(find.text('Your plan rates · Gold'), findsOneWidget);
    });

    testWidgets('keeps loaded plan rates when a refresh promo read fails', (
      tester,
    ) async {
      final page = await _pump(tester, role: 'girl', setup: _plan);
      expect(find.text('Your plan rates · Gold'), findsOneWidget);
      final before = _requests(page, '/host/plans/current');

      page.home.kit.adapter.on(
        'GET',
        '/host/plans/current',
        (_) => throw DioException(
          type: DioExceptionType.connectionError,
          requestOptions: RequestOptions(path: '/host/plans/current'),
        ),
      );

      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();

      expect(_requests(page, '/host/plans/current'), before + 1);
      expect(find.text('Your plan rates · Gold'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('home-promo-rates-failed')),
        findsNothing,
      );
      expect(find.byType(ErrorNote), findsNothing);
    });

    testWidgets('tapping it opens the host plans', (tester) async {
      await _pump(tester, role: 'girl', setup: _plan);
      await _tap(tester, find.byKey(const ValueKey('home-promo-rates')));
      expect(find.text('page-host-plans'), findsOneWidget);
    });

    testWidgets('a refused plan read leaves no card and no error', (
      tester,
    ) async {
      await _pump(
        tester,
        role: 'girl',
        setup: (home) {
          _plan(home);
          home.hostPlanStatus = 403;
        },
      );
      expect(find.byType(HomePlanRatesCard), findsNothing);
      expect(find.byType(ErrorNote), findsNothing);
      expect(find.text('Active Boys'), findsOneWidget);
    });

    testWidgets('no plan: no card', (tester) async {
      await _pump(tester, role: 'girl');
      expect(find.byType(HomePlanRatesCard), findsNothing);
    });

    testWidgets('a girl never reads wallet packs', (tester) async {
      final page = await _pump(
        tester,
        role: 'girl',
        checkout: true,
        setup: _plan,
      );
      expect(_requests(page, '/wallet/packages'), 0);
      expect(_requests(page, '/host/plans/current'), 1);
    });
  });
}
