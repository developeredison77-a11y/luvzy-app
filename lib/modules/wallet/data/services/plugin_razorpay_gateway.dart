import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../domain/services/razorpay_gateway.dart';

/// The Razorpay plugin behind [RazorpayGateway]. Only registered when the
/// `.env` checkout lock is open (`LUVZY_RAZORPAY_CHECKOUT=true`).
class PluginRazorpayGateway implements RazorpayGateway {
  PluginRazorpayGateway() {
    _razorpay
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onWallet);
  }

  final _razorpay = Razorpay();
  final _controller = StreamController<RazorpayEvent>.broadcast();

  @override
  Stream<RazorpayEvent> get events => _controller.stream;

  void _onSuccess(PaymentSuccessResponse response) => _controller.add(
    RazorpaySuccess(
      paymentId: response.paymentId,
      orderId: response.orderId,
      signature: response.signature,
    ),
  );

  void _onError(PaymentFailureResponse response) => _controller.add(
    RazorpayFailure(
      code: response.code,
      message: response.message,
      cancelled: response.code == Razorpay.PAYMENT_CANCELLED,
    ),
  );

  void _onWallet(ExternalWalletResponse response) =>
      _controller.add(RazorpayExternalWallet(response.walletName));

  @override
  void open(Map<String, Object?> options) {
    try {
      _razorpay.open(Map<String, dynamic>.of(options));
    } on Object {
      _controller.add(
        const RazorpayFailure(
          code: Razorpay.UNKNOWN_ERROR,
          message: null,
          cancelled: false,
          couldNotOpen: true,
        ),
      );
    }
  }

  @override
  void dispose() {
    _razorpay.clear();
    _controller.close();
  }
}

/// Stands in for the plugin while the lock is off: never touches Razorpay.
class DisabledRazorpayGateway implements RazorpayGateway {
  const DisabledRazorpayGateway();

  @override
  Stream<RazorpayEvent> get events => const Stream.empty();

  @override
  void open(Map<String, Object?> options) {}

  @override
  void dispose() {}
}
