// The wallet page shows a toast when background Play recovery reports a live
// purchase a test server refused.
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';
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
import '../../fakes/wallet/wallet_kit.dart';
import '../../helpers/pump_app.dart';

class _CallActivity implements WatchCallActivity {
  @override
  Stream<CallActivity> call() => const Stream.empty();
}

class _NoticeWalletBloc extends WalletBloc {
  _NoticeWalletBloc(WalletRepositoryImpl repository)
    : super(
        getSummary: GetWalletSummary(repository),
        getPackages: GetCoinPackages(repository),
        getTransactions: GetWalletTransactions(repository),
        getOrders: GetWalletOrders(repository),
        watchChanges: WatchWalletChanges(repository),
        watchCallActivity: _CallActivity(),
      );

  final refused = StreamController<void>.broadcast(sync: true);

  @override
  Stream<void> get liveRefusedNotices => refused.stream;
}

void main() {
  testWidgets('a live purchase refused in the background shows its toast', (
    tester,
  ) async {
    const empty = <String, Object?>{
      'data': <Object?>[],
      'meta': {'current_page': 1, 'last_page': 1},
    };
    final kit = ModuleTestKit();
    kit.adapter
      ..reply('GET', '/wallet', 200, {
        'data': {
          'balance': 5,
          'payments': {'enabled': true, 'platform': 'android'},
        },
      })
      ..reply('GET', '/wallet/packages', 200, {'data': <Object?>[]})
      ..reply('GET', '/wallet/transactions', 200, empty)
      ..reply('GET', '/wallet/orders', 200, empty);
    final repository = WalletRepositoryImpl(
      WalletRemoteDataSource(kit.api),
      kit.hub,
    );
    final wallet = _NoticeWalletBloc(repository)..add(const WalletStarted());
    final gateway = FakeRazorpayGateway();
    final purchase = PurchaseBloc(
      checkoutEnabled: true,
      gateway: gateway,
      billing: FakeAlternativeBilling(),
      createOrder: CreateCoinOrder(repository),
      verifyOrder: VerifyCoinOrder(repository),
      reportFailure: ReportCoinOrderFailure(repository),
      getOrder: GetCoinOrder(repository),
    );
    addTearDown(() async {
      await wallet.close();
      await wallet.refused.close();
      await purchase.close();
      await gateway.controller.close();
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

    wallet.refused.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text(appText.walletPurchasePlayLiveRefused), findsOneWidget);
    await settleToasts(tester);
  });
}
