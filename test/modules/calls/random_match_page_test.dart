// The Random Call page inside the app's call flow: copy, cancel, countdown,
// the one preconfirmed call, coins and failure panels.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/query_play_products.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/safety/block/presentation/widgets/block_member_sheet.dart';
import 'package:luvzy_app/modules/safety/domain/entities/member_report.dart';
import 'package:luvzy_app/modules/safety/report/presentation/widgets/report_member_sheet.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/random_match.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/call_confirm_sheet.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/modules/calls/random/presentation/bloc/random_match_bloc.dart';
import 'package:luvzy_app/modules/calls/random/presentation/bloc/random_match_event.dart';
import 'package:luvzy_app/modules/calls/random/presentation/bloc/random_match_state.dart';
import 'package:luvzy_app/modules/calls/random/presentation/pages/random_match_page.dart';
import 'package:luvzy_app/modules/calls/random/presentation/widgets/random_match_orbit.dart';
import 'package:luvzy_app/modules/home/domain/entities/home_promo.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_package.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/create_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/report_coin_order_failure.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_coin_order.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_event.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_state.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/widgets/coin_pack_card.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/widgets/coin_pack_grid.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';
import '../../fakes/calls/random_match_fakes.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../fakes/wallet/wallet_kit.dart';

final _en = appText;

const _pack = CoinPackage(
  id: 1,
  code: 'STARTER',
  name: 'Starter',
  coins: 100,
  bonusCoins: 10,
  totalCoins: 110,
  priceMinor: 2000,
  currency: 'INR',
);

const _playPack = CoinPackage(
  id: 1,
  code: 'STARTER',
  name: 'Starter',
  coins: 100,
  bonusCoins: 10,
  totalCoins: 110,
  priceMinor: 900,
  currency: 'INR',
  playProductId: 'coins_starter',
);

const _playProduct = PlayProduct(
  productId: 'coins_starter',
  formattedPrice: '₹10.00',
  priceMicros: 10000000,
  currencyCode: 'INR',
);

/// An active-call bloc that ignores call requests: the test scripts what the
/// call flow shows with `show`.
class _DeafActiveCallBloc extends ScriptedActiveCallBloc {
  _DeafActiveCallBloc(CallHarness h) : super(h, const ActiveCallIdle());

  @override
  void add(ActiveCallEvent event) {
    if (event is OutgoingCallRequested) {
      events.add(event);
      return;
    }
    super.add(event);
  }
}

/// A purchase bloc that records requests and succeeds on demand.
class _ScriptedPurchaseBloc extends PurchaseBloc {
  _ScriptedPurchaseBloc._(
    ScriptedWalletRepository repo,
    FakeRazorpayGateway gateway,
  ) : super(
        checkoutEnabled: true,
        gateway: gateway,
        billing: FakeAlternativeBilling(),
        createOrder: CreateCoinOrder(repo),
        verifyOrder: VerifyCoinOrder(repo),
        reportFailure: ReportCoinOrderFailure(repo),
        getOrder: GetCoinOrder(repo),
        platformName: () => 'ios',
      );

  factory _ScriptedPurchaseBloc() => _ScriptedPurchaseBloc._(
    ScriptedWalletRepository(
      onCreate: () async => throw UnimplementedError(),
      onVerify: () async => throw UnimplementedError(),
      onOrder: () async => throw UnimplementedError(),
    ),
    FakeRazorpayGateway(),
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

  void succeed() =>
      emit(const PurchaseSucceeded(coinsAdded: 110, balance: 150));
}

class _Rig {
  _Rig({this.deaf = false, this.scriptedPurchase = false}) {
    // Test photos cannot load (no network); the ring then draws its fallback.
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is NetworkImageLoadException) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);
    api = GatedHttpAdapter()
      ..reply('POST', '/calls', 201, sessionBody(callJson()))
      ..reply('GET', '/calls/5', 200, callBody(callJson()))
      ..reply(
        'POST',
        '/calls/5/cancel',
        200,
        callBody(callJson(status: 'cancelled')),
      );
    purchase = PurchaseRig(ModuleTestKit());
    if (scriptedPurchase) scripted = _ScriptedPurchaseBloc();
    bloc = RandomMatchBloc(
      findMatch: find,
      confirmMatch: confirm,
      getPromo: promo,
      getWallet: wallet,
      watchWallet: changes,
      queryPlayProducts: QueryPlayProducts(
        play,
        userChoiceEnabled: () => false,
      ),
    );
    calls = CallRig(
      api: api,
      activeCall: deaf ? (h) => deaf_ = _DeafActiveCallBloc(h) : null,
      extraRoutes: [
        GoRoute(
          path: AppRoutes.randomCall,
          builder: (context, state) => MultiBlocProvider(
            providers: [
              BlocProvider<RandomMatchBloc>.value(value: bloc),
              BlocProvider<PurchaseBloc>.value(
                value: scripted ?? purchase.bloc,
              ),
            ],
            child: RandomMatchPage(
              reportSheet: (context, target) async {
                reports.add(target);
                return const ReportOutcome(duplicate: false, blocked: true);
              },
              blockSheet: (context, target) async {
                blocks.add(target);
                return null;
              },
            ),
          ),
        ),
      ],
    );
  }

  final bool deaf;
  final bool scriptedPurchase;
  final reports = <ReportTarget>[];
  final blocks = <BlockTarget>[];
  _ScriptedPurchaseBloc? scripted;
  _DeafActiveCallBloc? deaf_;
  _DeafActiveCallBloc get active => deaf_!;
  late final GatedHttpAdapter api;
  late final PurchaseRig purchase;
  late final RandomMatchBloc bloc;
  late final CallRig calls;
  final find = FakeFindRandomMatch();
  final confirm = FakeConfirmRandomMatch();
  final promo = FakeGetHomePromo();
  final wallet = FakeGetWalletSummary();
  final changes = FakeWatchWalletChanges();
  final play = FakePlayBilling()..products = const [_playProduct];

  GoRouter get router => calls.router;

  String get location =>
      router.routerDelegate.currentConfiguration.uri.toString();

  /// Opens the page the way Random Call does, and starts the search.
  Future<void> open(WidgetTester tester) async {
    await calls.pump(tester);
    router.push(AppRoutes.randomCall);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    bloc.add(const RandomMatchStarted());
    await tester.pump();
  }

  Future<void> tearDown(WidgetTester tester) async {
    await calls.tearDown(tester);
    // In the widget-test zone a close() future does not complete.
    unawaited(bloc.close());
    unawaited(changes.changes.close());
    unawaited(purchase.dispose());
    unawaited(scripted?.close());
  }
}

Future<void> _pumpFor(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

void main() {
  testWidgets('no report or block without the host id', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('random-report')), findsNothing);
    expect(find.byKey(const ValueKey('random-block')), findsNothing);
    await rig.tearDown(tester);
  });

  testWidgets('report and block use the matched user id', (tester) async {
    final rig = _Rig();
    rig.find.handler = (n, _) async {
      final host = fakeHost(n);
      return RandomMatch(
        type: CallType.video,
        balance: 100,
        host: RandomMatchHost(
          profileKey: host.profileKey,
          matchToken: host.matchToken,
          name: host.name,
          age: host.age,
          photoUrl: null,
          online: true,
          paidHost: true,
          billable: true,
          coinsPerMinute: 40,
          userId: 70 + n,
        ),
      );
    };
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    final block = find.byKey(const ValueKey('random-block'));
    await tester.ensureVisible(block);
    await tester.tap(block);
    await tester.pump();
    expect(rig.blocks.single.userId, 71);
    final report = find.byKey(const ValueKey('random-report'));
    await tester.ensureVisible(report);
    await tester.tap(report);
    await tester.pump();
    expect(rig.reports.single.userId, 71);
    expect(rig.reports.single.source, ReportSource.randomMatch);
    // Reported and blocked: the search goes on for someone else.
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(rig.find.calls.last, ['key-1']);
    await rig.tearDown(tester);
  });

  testWidgets('searching shows the copy and a running orbit', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    expect(find.text(_en.randomMatchTitleLead), findsOneWidget);
    expect(find.text(_en.randomMatchTitleAccent), findsOneWidget);
    expect(find.text(_en.randomMatchLabel), findsOneWidget);
    expect(find.text(_en.randomMatchSearching), findsOneWidget);
    expect(find.text(_en.randomMatchFewSeconds), findsOneWidget);
    expect(find.text(_en.randomMatchCancel), findsOneWidget);
    expect(
      tester.widget<RandomMatchOrbit>(find.byType(RandomMatchOrbit)).animate,
      isTrue,
    );
    await rig.tearDown(tester);
  });

  testWidgets('the orbit stops while another route covers the page', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester);
    rig.router.push(AppRoutes.wallet);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester
          .widget<RandomMatchOrbit>(
            find.byType(RandomMatchOrbit, skipOffstage: false),
          )
          .animate,
      isFalse,
    );
    await rig.tearDown(tester);
  });

  testWidgets('Cancel closes the page and places no call', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    await tester.tap(find.text(_en.randomMatchCancel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(rig.bloc.state, isA<RandomMatchCancelled>());
    expect(rig.location, '/home');
    expect(rig.api.sent('POST', '/calls'), isEmpty);
    await rig.tearDown(tester);
  });

  testWidgets('the countdown runs 5 to 1, then one preconfirmed call', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(rig.bloc.state, isA<RandomMatchCountdown>());
    // No orbit and no confirmation sheet during the countdown.
    expect(find.byType(RandomMatchOrbit), findsNothing);
    expect(find.text(_en.randomMatchWaiting), findsOneWidget);
    expect(find.text(_en.callsRandomConnectingIn(5)), findsWidgets);
    expect(find.text(_en.callsConfirmBillingFree), findsNothing);
    expect(
      find.textContaining('First minute: 40 coins · Available: 100 coins'),
      findsOneWidget,
    );
    for (var left = 4; left >= 1; left--) {
      await tester.pump(const Duration(seconds: 1));
      expect(
        (rig.bloc.state as RandomMatchCountdown).secondsLeft,
        left,
        reason: '$left',
      );
    }
    expect(rig.api.sent('POST', '/calls'), isEmpty);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CallConfirmSheet), findsNothing);
    final sent = rig.api.sent('POST', '/calls').toList();
    expect(sent, hasLength(1));
    expect(sent.single.json['random'], isTrue);
    expect(sent.single.json['profile_key'], 'conf-key-1');
    expect(sent.single.json['type'], 'video');
    expect(sent.single.json.containsKey('callee_id'), isFalse);
    expect(rig.confirm.tokens, hasLength(1));
    expect(find.byType(LiveCallPage), findsOneWidget);
    await rig.tearDown(tester);
  });

  testWidgets('Shuffle shows the shuffling copy', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    await tester.tap(find.text(_en.randomMatchShuffle));
    await tester.pump();
    expect(rig.bloc.state, isA<RandomMatchShuffling>());
    expect(find.text(_en.randomMatchTitleNew), findsOneWidget);
    expect(find.text(_en.randomMatchShuffling), findsOneWidget);
    await _pumpFor(tester, const Duration(milliseconds: 1500));
    expect(rig.find.calls.last, ['key-1']);
    await rig.tearDown(tester);
  });

  testWidgets('not enough coins with checkout locked: text and View packs', (
    tester,
  ) async {
    final rig = _Rig();
    rig.find.handler = (n, e) => Future.error(
      const Failure(
        FailureKind.validation,
        statusCode: 422,
        requiredCoins: 40,
        balance: 10,
      ),
    );
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(rig.bloc.state, isA<RandomMatchInsufficientCoins>());
    expect(find.text(_en.randomMatchNotEnough(40, 10)), findsWidgets);
    expect(find.text(_en.randomMatchViewPacks), findsOneWidget);
    await tester.tap(find.text(_en.randomMatchViewPacks));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('wallet page'), findsOneWidget);
    await rig.tearDown(tester);
  });

  testWidgets('not enough coins with checkout offered shows the packs', (
    tester,
  ) async {
    final rig = _Rig();
    rig.promo.result = const HomeCoinPacksPromo([_pack], platform: 'android');
    rig.find.handler = (n, e) => Future.error(
      const Failure(
        FailureKind.validation,
        statusCode: 422,
        requiredCoins: 40,
        balance: 10,
      ),
    );
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CoinPackGrid), findsOneWidget);
    expect(find.text(_en.randomMatchViewPacks), findsNothing);
    // Razorpay: the server's price.
    expect(find.text('₹20.00'), findsOneWidget);
    expect(find.text(_en.randomMatchNotEnough(40, 10)), findsWidgets);
    await rig.tearDown(tester);
  });

  testWidgets('no one online offers Try again', (tester) async {
    final rig = _Rig();
    rig.find.handler = (n, e) => n == 1
        ? Future.error(
            const Failure(
              FailureKind.conflict,
              statusCode: 409,
              code: 'no_hosts_available',
              exhausted: false,
            ),
          )
        : Future.value(fakeMatch(n));
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.text(_en.randomMatchNoHosts), findsOneWidget);
    expect(find.text(_en.randomMatchTryAgain), findsOneWidget);
    await tester.tap(find.text(_en.randomMatchTryAgain));
    await tester.pump();
    expect(rig.bloc.state, isA<RandomMatchSearching>());
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(rig.find.calls, hasLength(2));
    await rig.tearDown(tester);
  });

  testWidgets('a vanished host offers Find someone else', (tester) async {
    final rig = _Rig();
    rig.find.handler = (n, e) => Future.error(
      const Failure(
        FailureKind.conflict,
        statusCode: 409,
        code: 'matched_host_unavailable',
      ),
    );
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.text(_en.randomMatchHostGone), findsOneWidget);
    expect(find.text(_en.randomMatchFindElse), findsOneWidget);
    await rig.tearDown(tester);
  });

  testWidgets('a small screen with large text does not overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final rig = _Rig();
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    await rig.tearDown(tester);
  });

  /// Runs search and countdown to the one `POST /calls`.
  Future<void> toHandOff(WidgetTester tester, _Rig rig) async {
    await rig.open(tester);
    // Stop the moment the call is handed over: the 5-second wait starts.
    for (var i = 0; i < 300; i++) {
      if (rig.bloc.state is RandomMatchCallInitiated) break;
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(rig.bloc.state, isA<RandomMatchCallInitiated>());
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('after the hand-off', () {
    testWidgets('a 409 from POST /calls shows the host as gone', (
      tester,
    ) async {
      final rig = _Rig(deaf: true);
      await toHandOff(tester, rig);
      rig.active.show(
        const ActiveCallStartFailed(
          reason: CallStartFailureReason.busy,
          video: true,
          failure: Failure(FailureKind.conflict, statusCode: 409),
        ),
      );
      await tester.pump();
      expect(rig.bloc.state, isA<RandomMatchHostUnavailable>());
      expect(find.text(_en.randomMatchHostGone), findsOneWidget);
      await rig.tearDown(tester);
    });

    testWidgets('another start failure shows Try again', (tester) async {
      final rig = _Rig(deaf: true);
      await toHandOff(tester, rig);
      rig.active.show(
        const ActiveCallStartFailed(
          reason: CallStartFailureReason.unavailable,
          video: true,
        ),
      );
      await tester.pump();
      expect(rig.bloc.state, isA<RandomMatchFailed>());
      expect(find.text(_en.randomMatchTryAgain), findsOneWidget);
      await rig.tearDown(tester);
    });

    testWidgets('a 422 from POST /calls opens the coins sheet', (tester) async {
      final rig = _Rig(deaf: true);
      await toHandOff(tester, rig);
      rig.active.show(
        const ActiveCallStartFailed(
          reason: CallStartFailureReason.insufficientCoins,
          video: true,
          requiredCoins: 40,
          balance: 10,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final state = rig.bloc.state;
      expect(state, isA<RandomMatchInsufficientCoins>());
      expect((state as RandomMatchInsufficientCoins).requiredCoins, 40);
      expect(find.text(_en.randomMatchNotEnough(40, 10)), findsWidgets);
      await rig.tearDown(tester);
    });

    testWidgets(
      'a permissionDenied start failure closes the page without a failure',
      (tester) async {
        final rig = _Rig(deaf: true);
        await toHandOff(tester, rig);
        rig.active.show(
          const ActiveCallStartFailed(
            reason: CallStartFailureReason.permissionDenied,
            video: true,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await _pumpFor(tester, const Duration(seconds: 1));
        expect(find.byType(RandomMatchPage), findsNothing);
        expect(rig.location, '/home');
        expect(rig.bloc.state, isNot(isA<RandomMatchFailed>()));
        await rig.tearDown(tester);
      },
    );

    testWidgets(
      'a permissionBlocked start failure closes the page without a failure',
      (tester) async {
        final rig = _Rig(deaf: true);
        await toHandOff(tester, rig);
        rig.active.show(
          const ActiveCallStartFailed(
            reason: CallStartFailureReason.permissionBlocked,
            video: true,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await _pumpFor(tester, const Duration(seconds: 1));
        expect(find.byType(RandomMatchPage), findsNothing);
        expect(rig.location, '/home');
        expect(rig.bloc.state, isNot(isA<RandomMatchFailed>()));
        await rig.tearDown(tester);
      },
    );

    testWidgets('the page closes once the call ended and it is current', (
      tester,
    ) async {
      final rig = _Rig(deaf: true);
      await toHandOff(tester, rig);
      rig.active.show(const ActiveCallStarting(video: true, speakerOn: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LiveCallPage), findsOneWidget);
      // The call ends while the live call screen still covers the page.
      rig.active.show(const ActiveCallIdle());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _pumpFor(tester, const Duration(seconds: 1));
      expect(find.byType(LiveCallPage), findsNothing);
      expect(rig.location, '/home');
      await rig.tearDown(tester);
    });

    testWidgets('a call flow that never answers fails after 5 seconds', (
      tester,
    ) async {
      final rig = _Rig(deaf: true);
      await toHandOff(tester, rig);
      await tester.pump(const Duration(seconds: 4));
      expect(rig.bloc.state, isA<RandomMatchCallInitiated>());
      await tester.pump(const Duration(seconds: 1, milliseconds: 200));
      expect(rig.bloc.state, isA<RandomMatchFailed>());
      expect(find.text(_en.randomMatchTryAgain), findsOneWidget);
      await rig.tearDown(tester);
    });

    testWidgets('Back before the call is seen cancels and leaves', (
      tester,
    ) async {
      final rig = _Rig(deaf: true);
      await toHandOff(tester, rig);
      await back(tester);
      expect(rig.bloc.state, isA<RandomMatchCancelled>());
      expect(rig.location, '/home');
      await rig.tearDown(tester);
    });

    testWidgets('Back is ignored once the call is under way', (tester) async {
      final rig = _Rig(deaf: true);
      await toHandOff(tester, rig);
      rig.active.show(const ActiveCallStarting(video: true, speakerOn: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      rig.router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await back(tester);
      expect(rig.bloc.state, isA<RandomMatchCallInitiated>());
      await rig.tearDown(tester);
    });
  });

  group('Back', () {
    testWidgets('while searching cancels', (tester) async {
      final rig = _Rig();
      await rig.open(tester);
      await back(tester);
      expect(rig.bloc.state, isA<RandomMatchCancelled>());
      expect(rig.location, '/home');
      await rig.tearDown(tester);
    });

    testWidgets('during the countdown cancels with no call', (tester) async {
      final rig = _Rig();
      await rig.open(tester);
      await _pumpFor(tester, const Duration(seconds: 3));
      expect(rig.bloc.state, isA<RandomMatchCountdown>());
      await back(tester);
      expect(rig.bloc.state, isA<RandomMatchCancelled>());
      expect(rig.location, '/home');
      await _pumpFor(tester, const Duration(seconds: 6));
      expect(rig.api.sent('POST', '/calls'), isEmpty);
      await rig.tearDown(tester);
    });

    testWidgets('on the coins panel cancels', (tester) async {
      final rig = _Rig();
      rig.find.handler = (n, e) => Future.error(
        const Failure(
          FailureKind.validation,
          statusCode: 422,
          requiredCoins: 40,
          balance: 10,
        ),
      );
      await rig.open(tester);
      await _pumpFor(tester, const Duration(seconds: 2));
      expect(rig.bloc.state, isA<RandomMatchInsufficientCoins>());
      // The first Back closes the coins sheet, the second leaves.
      await back(tester);
      expect(rig.bloc.state, isA<RandomMatchInsufficientCoins>());
      await back(tester);
      expect(rig.bloc.state, isA<RandomMatchCancelled>());
      expect(rig.location, '/home');
      await rig.tearDown(tester);
    });

    testWidgets('while connecting cancels and drops the answer', (
      tester,
    ) async {
      final rig = _Rig();
      final answer = Completer<RandomMatch>();
      rig.confirm.handler = (n, t) => answer.future;
      await rig.open(tester);
      await _pumpFor(tester, const Duration(seconds: 8));
      expect(rig.bloc.state, isA<RandomMatchConnecting>());
      await back(tester);
      expect(rig.bloc.state, isA<RandomMatchCancelled>());
      answer.complete(fakeMatch(1));
      await tester.pump();
      expect(rig.bloc.state, isA<RandomMatchCancelled>());
      expect(rig.api.sent('POST', '/calls'), isEmpty);
      await rig.tearDown(tester);
    });
  });

  group('app lifecycle', () {
    for (final away in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      testWidgets('$away pauses the countdown; resuming restarts at 5', (
        tester,
      ) async {
        final rig = _Rig();
        await rig.open(tester);
        await _pumpFor(tester, const Duration(seconds: 3));
        expect(rig.bloc.state, isA<RandomMatchCountdown>());

        final binding = tester.binding;
        // The framework only allows the real step order.
        final path = switch (away) {
          AppLifecycleState.inactive => [away],
          AppLifecycleState.hidden => [AppLifecycleState.inactive, away],
          _ => [AppLifecycleState.inactive, AppLifecycleState.hidden, away],
        };
        path.forEach(binding.handleAppLifecycleStateChanged);
        await tester.pump();
        expect((rig.bloc.state as RandomMatchCountdown).paused, isTrue);
        await _pumpFor(tester, const Duration(seconds: 10));
        expect(rig.api.sent('POST', '/calls'), isEmpty);
        expect(rig.bloc.state, isA<RandomMatchCountdown>());

        path.reversed.skip(1).forEach(binding.handleAppLifecycleStateChanged);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await _pumpFor(tester, const Duration(milliseconds: 300));
        // The match is confirmed again, then the countdown starts over.
        expect(rig.confirm.tokens, hasLength(1));
        final back = rig.bloc.state as RandomMatchCountdown;
        expect(back.paused, isFalse);
        expect(back.secondsLeft, 5);
        expect(rig.api.sent('POST', '/calls'), isEmpty);
        await rig.tearDown(tester);
      });
    }
  });

  testWidgets('buying a pack from the sheet searches again', (tester) async {
    final rig = _Rig(scriptedPurchase: true);
    rig.promo.result = const HomeCoinPacksPromo([_pack], platform: 'android');
    rig.find.handler = (n, e) => n == 1
        ? Future.error(
            const Failure(
              FailureKind.validation,
              statusCode: 422,
              requiredCoins: 40,
              balance: 10,
            ),
          )
        : Future.value(fakeMatch(n));
    rig.wallet.balance = 10;
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CoinPackGrid), findsOneWidget);

    await tester.tap(find.byType(CoinPackCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(_en.walletConfirmPackTitle), findsOneWidget);
    expect(rig.scripted!.requests, isEmpty);

    await tester.tap(find.text(_en.walletConfirmPackConfirm));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(rig.scripted!.requests.single.package, _pack);
    expect(rig.scripted!.requests.single.platform, 'android');
    // The packs stay while the purchase runs, the bought one in a spinner.
    final buying = rig.bloc.state as RandomMatchPurchasing;
    expect(buying.buyingId, 1);
    expect(find.byType(CoinPackGrid), findsOneWidget);
    expect(tester.widget<CoinPackGrid>(find.byType(CoinPackGrid)).busyId, 1);
    expect(
      tester.widget<CoinPackGrid>(find.byType(CoinPackGrid)).onBuy,
      isNull,
    );

    rig.wallet.balance = 160;
    rig.scripted!.succeed();
    await tester.pump();
    await _pumpFor(tester, const Duration(seconds: 3));
    expect(rig.find.calls, hasLength(2));
    expect(rig.find.calls.last, isEmpty);
    expect(rig.bloc.state, isA<RandomMatchCountdown>());
    await rig.tearDown(tester);
  });

  testWidgets('Play billing on in the Home promo reaches the purchase', (
    tester,
  ) async {
    final rig = _Rig(scriptedPurchase: true);
    rig.promo.result = const HomeCoinPacksPromo(
      [_playPack],
      platform: 'android',
      playBilling: true,
    );
    rig.find.handler = (n, e) => Future.error(
      const Failure(
        FailureKind.validation,
        statusCode: 422,
        requiredCoins: 40,
        balance: 10,
      ),
    );
    rig.wallet.balance = 10;
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CoinPackGrid), findsOneWidget);

    final offered = rig.bloc.state as RandomMatchInsufficientCoins;
    expect(offered.playBilling, isTrue);
    expect(offered.alternativeBilling, isFalse);

    // Play's price, not the server's ₹9.
    expect(find.text('₹10.00'), findsOneWidget);
    expect(find.text('₹9.00'), findsNothing);
    await tester.tap(find.byType(CoinPackCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text(_en.walletConfirmPackMessagePlay('110', '₹10.00')),
      findsOneWidget,
    );
    await tester.tap(find.text(_en.walletConfirmPackConfirm));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final request = rig.scripted!.requests.single;
    expect(request.package, _playPack);
    expect(request.platform, 'android');
    expect(request.playBilling, isTrue);
    expect(request.alternativeBilling, isFalse);
    await rig.tearDown(tester);
  });

  testWidgets('no Play price: a toast, no dialog, no purchase, then the price '
      'is asked again', (tester) async {
    final rig = _Rig(scriptedPurchase: true);
    rig.promo.result = const HomeCoinPacksPromo(
      [_playPack],
      platform: 'android',
      playBilling: true,
    );
    rig.play.productsError = const PlayBillingException('query_failed');
    rig.find.handler = (n, e) => Future.error(
      const Failure(
        FailureKind.validation,
        statusCode: 422,
        requiredCoins: 40,
        balance: 10,
      ),
    );
    rig.wallet.balance = 10;
    await rig.open(tester);
    await _pumpFor(tester, const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    rig.play.productsError = null;
    expect(find.text('—'), findsOneWidget);
    expect(find.text('₹9.00'), findsNothing);

    await tester.tap(find.byType(CoinPackCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text(_en.walletPlayPriceUnavailable), findsOneWidget);
    expect(find.text(_en.walletConfirmPackTitle), findsNothing);
    expect(rig.scripted!.requests, isEmpty);
    expect(rig.play.productQueries, 2);
    expect(find.text('₹10.00'), findsOneWidget);
    await settleToasts(tester);
    await rig.tearDown(tester);
  });
}
