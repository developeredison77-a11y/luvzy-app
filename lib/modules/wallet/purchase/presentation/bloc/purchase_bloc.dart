import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/api/dio_api_client.dart';
import '../../../../../core/errors/failure.dart';
import '../../../../../core/utils/uuid.dart';
import '../../../domain/entities/checkout.dart';
import '../../../domain/entities/coin_order.dart';
import '../../../domain/entities/payments_info.dart';
import '../../../domain/services/alternative_billing.dart';
import '../../../domain/services/razorpay_gateway.dart';
import '../../../domain/usecases/create_coin_order.dart';
import '../../../domain/usecases/get_coin_order.dart';
import '../../../domain/usecases/report_coin_order_failure.dart';
import '../../../domain/usecases/verify_coin_order.dart';
import 'purchase_event.dart';
import 'purchase_state.dart';

/// How a payment that is still being confirmed is followed.
class PurchaseTimings {
  const PurchaseTimings({
    this.pollInterval = const Duration(seconds: 2),
    this.maxPolls = 10,
  });

  final Duration pollInterval;
  final int maxPolls;
}

/// Buys a coin pack through Razorpay Checkout.
///
/// Double lock: with `checkoutEnabled` false (the `.env` default) a purchase
/// never reaches the server or Checkout; the server also withholds it per
/// platform. The server alone prices the order and credits the coins; this
/// bloc only carries its answers.
class PurchaseBloc extends Bloc<PurchaseEvent, PurchaseState> {
  PurchaseBloc({
    required bool checkoutEnabled,
    required RazorpayGateway gateway,
    required AlternativeBillingChoice billing,
    required CreateCoinOrder createOrder,
    required VerifyCoinOrder verifyOrder,
    required ReportCoinOrderFailure reportFailure,
    required GetCoinOrder getOrder,
    this.timings = const PurchaseTimings(),
    String Function() platformName = clientPlatformName,
    String Function() newKey = uuidV4,
  }) : _checkoutEnabled = checkoutEnabled,
       _gateway = gateway,
       _billing = billing,
       _createOrder = createOrder,
       _verifyOrder = verifyOrder,
       _reportFailure = reportFailure,
       _getOrder = getOrder,
       _platformName = platformName,
       _newKey = newKey,
       super(const PurchaseIdle()) {
    on<PurchaseRequested>(_onRequested);
    on<PurchaseGatewayEventReceived>(_onGatewayEvent);
    on<PurchaseAcknowledged>(_onAcknowledged);
    _events = gateway.events.listen(
      (event) => add(PurchaseGatewayEventReceived(event)),
    );
  }

  final PurchaseTimings timings;
  final bool _checkoutEnabled;
  final RazorpayGateway _gateway;
  final AlternativeBillingChoice _billing;
  final CreateCoinOrder _createOrder;
  final VerifyCoinOrder _verifyOrder;
  final ReportCoinOrderFailure _reportFailure;
  final GetCoinOrder _getOrder;
  final String Function() _platformName;
  final String Function() _newKey;

  late final StreamSubscription<RazorpayEvent> _events;

  /// One idempotency key per pack until its order settles, so a retry after
  /// a dismissed Checkout or a lost answer returns the same order.
  final Map<int, String> _keys = {};
  CoinOrder? _order;
  CheckoutPayload? _checkout;
  int? _packageId;

  void _onAcknowledged(
    PurchaseAcknowledged event,
    Emitter<PurchaseState> emit,
  ) {
    if (state is! PurchaseInProgress) emit(const PurchaseIdle());
  }

  Future<void> _onRequested(
    PurchaseRequested event,
    Emitter<PurchaseState> emit,
  ) async {
    if (state is PurchaseInProgress) return;
    final package = event.package;
    emit(const PurchaseInProgress(PurchasePhase.creatingOrder));
    _packageId = package.id;
    if (!_checkoutEnabled) {
      // The lock: never reach the server or Checkout.
      _clearOrder();
      emit(const PurchaseUnavailable(PurchaseUnavailableReason.notInApp));
      return;
    }
    final key = _keys.putIfAbsent(package.id, _newKey);
    try {
      String? externalToken;
      final platform = event.platform ?? _platformName();
      if (platform == 'android') {
        // Play Billing products are not set up yet, so only the alternative
        // (external transaction token) branch can proceed.
        final choice = await _billing.chooseBilling(package);
        if (isClosed) return;
        switch (choice) {
          case AlternativeBillingChosen(:final externalTransactionToken):
            externalToken = externalTransactionToken;
          case AlternativeBillingNotRequired():
            externalToken = null;
          case PlayBillingChosen() || AlternativeBillingUnavailable():
            _clearOrder();
            emit(const PurchaseUnavailable(PurchaseUnavailableReason.notInApp));
            return;
        }
      }
      final created = await _createOrder(
        packageId: package.id,
        idempotencyKey: key,
        externalTransactionToken: externalToken,
      );
      if (isClosed) return;
      final settled =
          created.order.status == CoinOrderStatus.paid ||
          created.order.status == CoinOrderStatus.processing;
      if (settled || created.checkout.isEmpty) {
        // The server replayed an order that is already settled or being
        // settled (no checkout then). Opening Checkout would fail.
        _keys.remove(package.id);
        _clearOrder();
        emit(const PurchasePending());
        return;
      }
      _order = created.order;
      _checkout = created.checkout;
      emit(const PurchaseInProgress(PurchasePhase.awaitingCheckout));
      _gateway.open(created.checkout.toCheckoutOptions());
    } on Failure catch (failure) {
      if (isClosed) return;
      // 409: the order behind this key was closed on the server (expired, or
      // replaced by a newer welcome order). A fresh key lets the next tap
      // create a new order instead of replaying the dead one.
      if (failure.kind == FailureKind.conflict) _keys.remove(package.id);
      _clearOrder();
      final withheld =
          failure.kind == FailureKind.unavailable ||
          failure.kind == FailureKind.forbidden;
      emit(
        withheld
            ? PurchaseUnavailable(
                failure.kind == FailureKind.forbidden &&
                        isPlatformBlockedReason(failure.reason)
                    ? PurchaseUnavailableReason.notInApp
                    : PurchaseUnavailableReason.server,
                failure: failure,
              )
            : PurchaseFailed(
                PurchaseFailureReason.requestFailed,
                failure: failure,
              ),
      );
    }
  }

  Future<void> _onGatewayEvent(
    PurchaseGatewayEventReceived event,
    Emitter<PurchaseState> emit,
  ) async {
    final order = _order;
    final current = state;
    if (order == null ||
        current is! PurchaseInProgress ||
        current.phase != PurchasePhase.awaitingCheckout) {
      return;
    }
    switch (event.event) {
      // Another page's Checkout (Home and the wallet each hold a purchase,
      // over one gateway): its payment is not this order's to verify.
      case RazorpaySuccess(:final orderId?) when orderId != _checkout?.orderId:
        return;
      case final RazorpaySuccess success:
        await _verify(order, success, emit);
      case final RazorpayFailure failure:
        await _recordFailure(order, failure, emit);
      case final RazorpayExternalWallet wallet:
        await _recordExternalWallet(order, wallet, emit);
    }
  }

  Future<void> _verify(
    CoinOrder order,
    RazorpaySuccess event,
    Emitter<PurchaseState> emit,
  ) async {
    emit(const PurchaseInProgress(PurchasePhase.verifying));
    try {
      final result = await _verifyOrder(
        orderId: order.id,
        razorpayOrderId: event.orderId ?? _checkout?.orderId ?? '',
        razorpayPaymentId: event.paymentId ?? '',
        razorpaySignature: event.signature ?? '',
      );
      if (isClosed) return;
      switch (result.order.status) {
        case CoinOrderStatus.paid:
          _succeed(order, result.balance, emit);
        case CoinOrderStatus.processing:
          await _pollUntilSettled(order, emit);
        default:
          _fail(
            const PurchaseFailed(PurchaseFailureReason.confirmFailed),
            emit,
          );
      }
    } on Failure catch (failure) {
      if (isClosed) return;
      if (failure.statusCode == 422 || failure.statusCode == 404) {
        _fail(
          PurchaseFailed(PurchaseFailureReason.requestFailed, failure: failure),
          emit,
        );
      } else {
        // The payment may have been captured even though verification did
        // not complete (offline, timeout). The webhook can still credit the
        // coins, so poll the order instead of reporting a failure.
        await _pollUntilSettled(order, emit);
      }
    }
  }

  Future<void> _pollUntilSettled(
    CoinOrder order,
    Emitter<PurchaseState> emit,
  ) async {
    emit(const PurchaseInProgress(PurchasePhase.processing));
    for (var attempt = 0; attempt < timings.maxPolls; attempt++) {
      await Future<void>.delayed(timings.pollInterval);
      if (isClosed) return;
      try {
        final latest = await _getOrder(order.id);
        if (isClosed) return;
        switch (latest.status) {
          case CoinOrderStatus.paid:
            _succeed(order, null, emit);
            return;
          case CoinOrderStatus.failed || CoinOrderStatus.expired:
            _fail(
              PurchaseFailed(
                PurchaseFailureReason.notCompleted,
                message: latest.failureReason,
              ),
              emit,
            );
            return;
          default:
            break;
        }
      } on Failure {
        // Keep polling; transient errors must not abandon a paid order.
      }
    }
    if (isClosed) return;
    _keys.remove(_packageId);
    _clearOrder();
    emit(const PurchasePending());
  }

  void _succeed(CoinOrder order, int? balance, Emitter<PurchaseState> emit) {
    _keys.remove(_packageId);
    _clearOrder();
    emit(PurchaseSucceeded(coinsAdded: order.coins, balance: balance));
  }

  Future<void> _recordFailure(
    CoinOrder order,
    RazorpayFailure event,
    Emitter<PurchaseState> emit,
  ) async {
    await _report(
      order,
      reason: event.cancelled ? 'cancelled' : 'failed',
      code: event.code?.toString(),
      description: event.message,
    );
    if (isClosed) return;
    // Only a dismissal before paying keeps the key (the same order is
    // reused on retry); any other result must not replay this order.
    if (!event.cancelled) _keys.remove(_packageId);
    _clearOrder();
    if (event.cancelled) {
      emit(const PurchaseCancelled());
    } else if (event.couldNotOpen) {
      emit(const PurchaseFailed(PurchaseFailureReason.checkoutUnavailable));
    } else {
      final text = event.message;
      emit(
        PurchaseFailed(
          PurchaseFailureReason.declined,
          message: text != null && text.isNotEmpty ? text : null,
        ),
      );
    }
  }

  Future<void> _recordExternalWallet(
    CoinOrder order,
    RazorpayExternalWallet event,
    Emitter<PurchaseState> emit,
  ) async {
    await _report(
      order,
      reason: 'failed',
      code: 'EXTERNAL_WALLET',
      description: 'External wallet selected: ${event.walletName ?? 'unknown'}',
    );
    if (isClosed) return;
    _keys.remove(_packageId);
    _clearOrder();
    emit(const PurchaseFailed(PurchaseFailureReason.walletUnsupported));
  }

  Future<void> _report(
    CoinOrder order, {
    required String reason,
    String? code,
    String? description,
  }) async {
    try {
      await _reportFailure(
        orderId: order.id,
        reason: reason,
        code: code,
        description: description,
      );
    } on Failure {
      // Recording the dismissal is best effort; the order stays retryable.
    }
  }

  void _fail(PurchaseFailed failed, Emitter<PurchaseState> emit) {
    _keys.remove(_packageId);
    _clearOrder();
    emit(failed);
  }

  void _clearOrder() {
    _order = null;
    _checkout = null;
  }

  @override
  Future<void> close() async {
    await _events.cancel();
    return super.close();
  }
}
