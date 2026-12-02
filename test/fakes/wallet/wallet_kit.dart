import 'dart:async';

import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/checkout.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_package.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/services/alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/razorpay_gateway.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/create_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/report_coin_order_failure.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_coin_order.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';

import '../support/module_test_kit.dart';

/// The pack the purchase tests buy.
const starterPack = CoinPackage(
  id: 1,
  code: 'STARTER',
  name: 'Starter',
  coins: 100,
  bonusCoins: 10,
  totalCoins: 110,
  priceMinor: 2000,
  currency: 'INR',
);

/// A server `order` payload with [status].
Map<String, Object?> orderJson(String status, {String? reason}) => {
  'id': 12,
  'status': status,
  'package_name': 'Starter',
  'coins': 110,
  'amount_minor': 2000,
  'price': '20.00',
  'currency': 'INR',
  'failure_reason': reason,
};

/// A server `checkout` payload (Razorpay test key).
const checkoutJson = <String, Object?>{
  'key': 'rzp_test_abc',
  'order_id': 'order_ABC',
  'amount': 2000,
  'currency': 'INR',
  'name': 'Luvzy',
  'description': 'Starter · 110 coins',
  'prefill': {'name': 'Asha', 'contact': '+919999999999'},
  'notes': {'purchase_id': '12'},
};

/// A [RazorpayGateway] that records `open` calls and lets a test emit
/// Checkout results.
class FakeRazorpayGateway implements RazorpayGateway {
  final controller = StreamController<RazorpayEvent>.broadcast();
  final opened = <Map<String, Object?>>[];

  @override
  Stream<RazorpayEvent> get events => controller.stream;

  @override
  void open(Map<String, Object?> options) => opened.add(options);

  void emit(RazorpayEvent event) => controller.add(event);

  @override
  void dispose() => controller.close();
}

/// An [AlternativeBillingChoice] answering [result] and recording asks.
class FakeAlternativeBilling implements AlternativeBillingChoice {
  AlternativeBillingResult result = const AlternativeBillingChosen(
    'ext-token-1',
  );
  final asked = <CoinPackage>[];

  @override
  Future<AlternativeBillingResult> chooseBilling(CoinPackage pack) async {
    asked.add(pack);
    return result;
  }
}

/// A [PurchaseBloc] over the real wallet repository and a fake API.
class PurchaseRig {
  PurchaseRig(
    this.kit, {
    this.checkoutEnabled = true,
    PurchaseTimings timings = const PurchaseTimings(
      pollInterval: Duration.zero,
      maxPolls: 3,
    ),
    String platform = 'ios',
  }) {
    final repository = WalletRepositoryImpl(
      WalletRemoteDataSource(kit.api),
      kit.hub,
    );
    bloc = PurchaseBloc(
      checkoutEnabled: checkoutEnabled,
      gateway: gateway,
      billing: billing,
      createOrder: CreateCoinOrder(repository),
      verifyOrder: VerifyCoinOrder(repository),
      reportFailure: ReportCoinOrderFailure(repository),
      getOrder: GetCoinOrder(repository),
      timings: timings,
      platformName: () => platform,
    );
  }

  final ModuleTestKit kit;
  final bool checkoutEnabled;
  final gateway = FakeRazorpayGateway();
  final billing = FakeAlternativeBilling();
  late final PurchaseBloc bloc;

  Future<void> dispose() async {
    await bloc.close();
    await gateway.controller.close();
    await kit.dispose();
  }
}

/// A scripted [WalletRepository] for tests that drive time with fake_async:
/// only the purchase calls exist, each answering through a callback.
class ScriptedWalletRepository implements WalletRepository {
  ScriptedWalletRepository({
    required this.onCreate,
    required this.onVerify,
    required this.onOrder,
  });

  final Future<CreatedOrder> Function() onCreate;
  final Future<VerifyResult> Function() onVerify;
  final Future<CoinOrder> Function() onOrder;
  int orderReads = 0;
  int reports = 0;

  @override
  Future<CreatedOrder> createOrder({
    required int packageId,
    required String idempotencyKey,
    String? externalTransactionToken,
  }) => onCreate();

  @override
  Future<VerifyResult> verify({
    required int orderId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) => onVerify();

  @override
  Future<void> reportFailure({
    required int orderId,
    required String reason,
    String? code,
    String? description,
    String? razorpayPaymentId,
  }) async => reports++;

  @override
  Future<CoinOrder> order(int orderId) {
    orderReads++;
    return onOrder();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected wallet request: ${invocation.memberName}');
}

/// A created order (`created`, with a Checkout payload) as the domain
/// returns it.
CreatedOrder createdOrder() => const CreatedOrder(
  order: CoinOrder(
    id: 12,
    status: CoinOrderStatus.created,
    packageName: 'Starter',
    coins: 110,
  ),
  checkout: CheckoutPayload(
    key: 'rzp_test_abc',
    orderId: 'order_ABC',
    amount: 2000,
    currency: 'INR',
    name: 'Luvzy',
    description: 'Starter · 110 coins',
    prefill: {},
    notes: {},
  ),
);

/// A [CoinOrder] with [status] for the scripted repository.
CoinOrder coinOrder(CoinOrderStatus status) =>
    CoinOrder(id: 12, status: status, packageName: 'Starter', coins: 110);
